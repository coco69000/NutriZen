const functions = require('firebase-functions');
const { onCall: onCallV2, HttpsError: HttpsErrorV2 } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');
const crypto = require('crypto');

admin.initializeApp();
const getDb = () => admin.firestore();

const BREVO_API_KEY = defineSecret('BREVO_API_KEY');
const BREVO_API_URL = 'https://api.brevo.com/v3/smtp/email';
const BREVO_SENDER_EMAIL = process.env.BREVO_SENDER_EMAIL || 'support.parrel@gmail.com';
const BREVO_SENDER_NAME = process.env.BREVO_SENDER_NAME || 'NutriZen';

async function sendBrevoEmail({ to, subject, htmlContent, textContent }) {
  const apiKey = BREVO_API_KEY.value()?.trim();
  if (!apiKey) {
    throw new HttpsErrorV2('failed-precondition', 'BREVO_API_KEY non configurée.');
  }

  const response = await fetch(BREVO_API_URL, {
    method: 'POST',
    headers: {
      accept: 'application/json',
      'api-key': apiKey,
      'content-type': 'application/json',
    },
    body: JSON.stringify({
      sender: { name: BREVO_SENDER_NAME, email: BREVO_SENDER_EMAIL },
      to: [{ email: to }],
      subject,
      htmlContent,
      ...(textContent ? { textContent } : {}),
    }),
  });

  if (!response.ok) {
    const errText = await response.text();
    console.error(`[Brevo] Erreur API ${response.status}:`, errText);
    throw new HttpsErrorV2('internal', `Échec d'envoi Brevo (${response.status}).`);
  }

  return await response.json();
}

function buildNutriZenEmailHtml({ title, intro, buttonLabel, buttonUrl, footerNote }) {
  return `<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${title}</title>
</head>
<body style="margin:0;padding:0;background-color:#f4f6fb;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#111827;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#ffffff;border-radius:16px;padding:32px;box-shadow:0 4px 20px rgba(0,0,0,0.06);">
          <tr>
            <td>
              <h1 style="margin:0 0 12px;font-size:22px;color:#111827;">${title}</h1>
              <p style="margin:0 0 24px;font-size:15px;line-height:1.5;color:#374151;">${intro}</p>
              <p style="margin:0 0 24px;">
                <a href="${buttonUrl}" style="display:inline-block;background:#10b981;color:#ffffff;text-decoration:none;padding:12px 24px;border-radius:10px;font-weight:600;font-size:15px;">${buttonLabel}</a>
              </p>
              <p style="margin:0;font-size:13px;line-height:1.5;color:#6b7280;">${footerNote}</p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;
}

let _cachedAppVersion = null;
let _cachedAppVersionAt = 0;
const APP_VERSION_CACHE_TTL_MS = 60 * 1000;

async function assertAppVersionValid(clientBuildNumber) {
  const now = Date.now();
  let config = _cachedAppVersion;
  if (!config || (now - _cachedAppVersionAt) > APP_VERSION_CACHE_TTL_MS) {
    const db = getDb();
    const configDoc = await db.collection('config').doc('app_version').get();
    config = configDoc.exists ? (configDoc.data() || {}) : {};
    _cachedAppVersion = config;
    _cachedAppVersionAt = now;
  }

  const minRequired = Number(config.minRequiredBuildNumber || 1);
  const isMaintenance = config.isMaintenance === true;
  const clientVersion = Number(clientBuildNumber || 0);

  if (isMaintenance) {
    throw new functions.https.HttpsError('unavailable', 'SERVEUR_EN_MAINTENANCE');
  }
  if (clientVersion > 0 && clientVersion < minRequired) {
    throw new functions.https.HttpsError('failed-precondition', 'VERSION_OBSOLETE');
  }
}

function getMimeTypeFromBase64(base64String) {
  if (!base64String) return 'image/jpeg';
  if (base64String.startsWith('/9j/')) return 'image/jpeg';
  if (base64String.startsWith('iVBORw0KGgo')) return 'image/png';
  if (base64String.startsWith('R0lGOD')) return 'image/gif';
  if (base64String.startsWith('UklGR')) return 'image/webp';
  return 'image/jpeg';
}

function getQuotaDateStr(tzOffsetMinutes) {
  const offset = typeof tzOffsetMinutes === 'number' && Number.isFinite(tzOffsetMinutes)
    ? Math.max(-720, Math.min(840, Math.trunc(tzOffsetMinutes)))
    : 0;
  return new Date(Date.now() + offset * 60 * 1000).toISOString().split('T')[0];
}

/**
 * Cloud Function Callable unifiée pour le TEXTE et les IMAGES via SiliconFlow (Qwen).
 * Optimisée avec minInstances: 1 et 512MB RAM pour éliminer les cold starts.
 */
exports.callAI = functions
  .runWith({ timeoutSeconds: 120, memory: '512MB', minInstances: 1 })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'L\'utilisateur doit être authentifié.');
    }

    if (!context.app) {
      console.warn(`[callAI] App Check token absent pour uid=${context.auth.uid}`);
    }

    await assertAppVersionValid(data?.clientBuildNumber);

    const uid = context.auth.uid;
    const prompt = data.prompt;
    const imageBase64 = data.imageBase64;

    if (imageBase64 && imageBase64.length > 3 * 1024 * 1024) {
      throw new functions.https.HttpsError('invalid-argument', 'Image trop volumineuse (max 3Mo).');
    }
    if (!prompt || typeof prompt !== 'string' || prompt.length > 6000) {
      throw new functions.https.HttpsError('invalid-argument', 'Le paramètre prompt est obligatoire et limité à 6000 caractères.');
    }

    // Validation stricte de apiType (Point 1)
    const allowedApiTypes = ['ai_api_calls', 'photo_analysis_ia', 'scan_analysis_ia'];
    let apiType = data.apiType || (imageBase64 ? 'photo_analysis_ia' : 'ai_api_calls');
    if (!allowedApiTypes.includes(apiType)) {
      throw new functions.https.HttpsError('invalid-argument', 'Type d\'API non autorisé.');
    }
    // Empêcher l'envoi d'une image sous un quota texte
    if (imageBase64 && apiType === 'ai_api_calls') {
      apiType = 'photo_analysis_ia';
    }

    const defaultModel = imageBase64 ? 'Qwen/Qwen2.5-VL-7B-Instruct' : 'Qwen/Qwen2.5-7B-Instruct';
    const requestedModel = data.model || defaultModel;

    const allowedModels = [
      'Qwen/Qwen2.5-7B-Instruct',
      'Qwen/Qwen2.5-VL-7B-Instruct',
      'Qwen/Qwen3-VL-8B-Instruct',
      'Qwen/Qwen2.5-VL-72B-Instruct',
      'Qwen/Qwen3.5-9B'
    ];

    if (!allowedModels.includes(requestedModel)) {
      throw new functions.https.HttpsError('invalid-argument', 'Modèle IA non autorisé.');
    }

    // Vérifier la clé API AVANT de décompter le quota (Point 8 & 10)
    const rawKey = process.env.SILICONFLOW_API_KEY;
    const apiKey = rawKey ? rawKey.trim() : null;
    if (!apiKey) {
      throw new functions.https.HttpsError(
        'internal',
        'Clé API SiliconFlow non configurée.'
      );
    }

    const db = getDb();
    // Fuseau horaire synchronisé avec le client (Point 11)
    const today = getQuotaDateStr(data.tzOffsetMinutes);
    const userRef = db.collection('users').doc(uid);
    const usageRef = userRef.collection('usageTracking').doc(today);
    const subscriptionRef = userRef.collection('subscription').doc('status');

    let wasQuotaDeducted = false;

    await db.runTransaction(async (transaction) => {
      const [subDoc, userDoc, usageDoc] = await Promise.all([
        transaction.get(subscriptionRef),
        transaction.get(userRef),
        transaction.get(usageRef)
      ]);

      const subData = subDoc.exists ? subDoc.data() : {};
      const expTs = subData.expirationDate;
      const isNotExpired = !expTs || expTs.toMillis() > Date.now();
      const isPremium = subData.isPremium === true && isNotExpired;
      const streak = (userDoc.exists && userDoc.data().loginStreak) ? userDoc.data().loginStreak : 0;

      // Plafonds sécurisés avec bonus streak plafonné à 25/jour (Point 3 & 54)
      let dailyLimit;
      if (isPremium) {
        if (apiType === 'photo_analysis_ia') dailyLimit = 30;
        else if (apiType === 'scan_analysis_ia') dailyLimit = 50;
        else dailyLimit = 100;
      } else {
        if (apiType === 'photo_analysis_ia') dailyLimit = 1;
        else if (apiType === 'scan_analysis_ia') dailyLimit = 5;
        else dailyLimit = Math.min(5 + Math.floor(streak / 5) * 3, 25);
      }

      const currentUsage = (usageDoc.exists && usageDoc.data()[apiType]) ? Math.max(0, usageDoc.data()[apiType]) : 0;

      if (currentUsage >= dailyLimit) {
        const msg = isPremium
          ? `Plafond de sécurité VIP journalier atteint (${dailyLimit}/j).`
          : `Limite quotidienne atteinte (${dailyLimit}/jour). Passez Premium !`;
        throw new functions.https.HttpsError('resource-exhausted', msg);
      }

      transaction.set(usageRef, {
        [apiType]: admin.firestore.FieldValue.increment(1),
        lastUpdate: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: admin.firestore.Timestamp.fromDate(new Date(Date.now() + 30 * 24 * 60 * 60 * 1000))
      }, { merge: true });

      wasQuotaDeducted = true;
    });

    let userContent;
    if (imageBase64) {
      const mimeType = getMimeTypeFromBase64(imageBase64);
      userContent = [
        {
          type: "image_url",
          image_url: {
            url: `data:${mimeType};base64,${imageBase64}`,
            detail: "auto"
          }
        },
        { type: "text", text: prompt }
      ];
    } else {
      userContent = prompt;
    }

    const systemPrompt = "You are an expert AI health, fitness, and nutrition assistant. Follow any language directive in the user prompt (defaulting to the prompt's language). Be clear, natural, accurate, and avoid repetition. Respond ONLY in valid JSON format.";

    const messages = [
      { role: "system", content: systemPrompt },
      { role: "user", content: userContent }
    ];

    // Moduler max_tokens pour éviter les troncatures sur les menus 7 jours (Point 9)
    let maxOutputTokens = 1000;
    if (prompt.includes('workout_plan') || prompt.includes('meals') || prompt.includes('semaine') || prompt.includes('programme')) {
      maxOutputTokens = 4096;
    } else if (apiType === 'photo_analysis_ia' || apiType === 'scan_analysis_ia') {
      maxOutputTokens = 1500;
    }

    try {
      // Température autorisée jusqu'à 0.85 (Point 34)
      const safeTemp = Math.min(Math.max(typeof data.temperature === 'number' ? data.temperature : 0.4, 0.1), 0.85);

      const modelsToTry = imageBase64
        ? Array.from(new Set([requestedModel, 'Qwen/Qwen3-VL-8B-Instruct', 'Qwen/Qwen2.5-VL-7B-Instruct', 'Qwen/Qwen2.5-VL-72B-Instruct']))
        : [requestedModel];

      let jsonResult = null;
      let lastError = null;

      for (const candidateModel of modelsToTry) {
        const requestBody = {
          model: candidateModel,
          messages: messages,
          temperature: safeTemp,
          top_p: 0.85,
          max_tokens: maxOutputTokens
        };

        if (!imageBase64) {
          requestBody.frequency_penalty = 0.3;
          requestBody.presence_penalty = 0.1;
        }

        if (candidateModel.includes('Qwen3')) {
          requestBody.enable_thinking = false;
        }

        if (!imageBase64 && !candidateModel.includes('VL')) {
          requestBody.response_format = { type: "json_object" };
        }

        const response = await fetch('https://api.siliconflow.com/v1/chat/completions', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${apiKey}`,
          },
          body: JSON.stringify(requestBody),
        });

        if (!response.ok) {
          const errText = await response.text();
          console.error(`SiliconFlow Error (${candidateModel}):`, response.status, errText);
          lastError = new Error(`API_ERROR_${response.status}`);
          continue;
        }

        const parsed = await response.json();
        const finishReason = parsed?.choices?.[0]?.finish_reason;
        if (finishReason === 'length') {
          console.error(`SiliconFlow JSON truncated (${candidateModel}, finish_reason=length)`);
          lastError = new Error('RESPONSE_TRUNCATED');
          continue;
        }

        jsonResult = parsed;
        break;
      }

      if (!jsonResult) {
        throw lastError || new Error('API_ERROR_UNKNOWN');
      }

      return { success: true, data: jsonResult };

    } catch (error) {
      console.error('CallAI Exception:', error);
      if (wasQuotaDeducted) {
        try {
          await usageRef.set({ [apiType]: admin.firestore.FieldValue.increment(-1) }, { merge: true });
        } catch (refundErr) {
          console.error('Erreur remboursement quota:', refundErr);
        }
      }
      if (error instanceof functions.https.HttpsError) throw error;
      throw new functions.https.HttpsError('internal', 'Erreur lors de l\'analyse IA.');
    }
  });

exports.simulatePurchase = functions.https.onCall(async (data, context) => {
  if (process.env.FUNCTIONS_EMULATOR !== 'true') {
    throw new functions.https.HttpsError(
      'permission-denied',
      'Cette fonction de test est désactivée en environnement de production.'
    );
  }

  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Non authentifié.');
  }

  const uid = context.auth.uid;
  const isPremium = data.isPremium === true;

  try {
    const subscriptionRef = admin.firestore().collection('users').doc(uid).collection('subscription').doc('status');
    await subscriptionRef.set({
      isPremium: isPremium,
      updateDate: admin.firestore.FieldValue.serverTimestamp()
    }, { merge: true });

    const userRecord = await admin.auth().getUser(uid);
    const currentClaims = userRecord.customClaims || {};
    if (isPremium) currentClaims.isPremium = true;
    else delete currentClaims.isPremium;

    await admin.auth().setCustomUserClaims(uid, currentClaims);

    return { success: true, message: 'Statut mis à jour (Émulateur)' };
  } catch (error) {
    console.error('Erreur simulatePurchase:', error);
    throw new functions.https.HttpsError('internal', 'Erreur lors de la simulation d\'achat.');
  }
});

exports.updateUserStreak = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  if (!context.app) {
    console.warn(`[updateUserStreak] App Check token absent pour uid=${context.auth.uid}`);
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const db = getDb();
  const uid = context.auth.uid;
  const userRef = db.collection('users').doc(uid);

  // Validation de clientDate contre la date serveur UTC (±24h max) (Point 3)
  const serverNow = new Date();
  const serverDateStr = serverNow.toISOString().split('T')[0];
  let todayStr = serverDateStr;

  if (data && typeof data.clientDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(data.clientDate)) {
    const [y, m, d] = data.clientDate.split('-').map(Number);
    const clientMs = Date.UTC(y, m - 1, d);
    const serverMs = Date.UTC(serverNow.getUTCFullYear(), serverNow.getUTCMonth(), serverNow.getUTCDate());
    if (Math.abs(clientMs - serverMs) <= 24 * 60 * 60 * 1000) {
      todayStr = data.clientDate;
    }
  }

  return db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    const userData = userDoc.exists ? userDoc.data() : {};

    const lastLoginStr = userData.lastLoginDate;
    let streak = userData.loginStreak || 0;

    if (lastLoginStr === todayStr) {
      return { streak: streak, message: 'Déjà comptabilisé aujourd\'hui' };
    }

    if (lastLoginStr) {
      const lastDateParts = lastLoginStr.split('-').map(Number);
      const todayDateParts = todayStr.split('-').map(Number);
      const lastDate = new Date(Date.UTC(lastDateParts[0], lastDateParts[1] - 1, lastDateParts[2]));
      const todayDate = new Date(Date.UTC(todayDateParts[0], todayDateParts[1] - 1, todayDateParts[2]));

      const diffTime = todayDate.getTime() - lastDate.getTime();
      const daysDiff = Math.round(diffTime / (1000 * 60 * 60 * 24));

      if (daysDiff === 1) {
        streak += 1;
      } else if (daysDiff > 1) {
        streak = 1;
      }
    } else {
      streak = 1;
    }

    streak = Math.min(streak, 365);

    transaction.set(userRef, {
      lastLoginDate: todayStr,
      loginStreak: streak,
      lastActive: admin.firestore.FieldValue.serverTimestamp()
    }, { merge: true });

    return { streak: streak, message: 'Série mise à jour avec succès' };
  });
});

exports.evaluateAndAwardBadges = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  if (!context.app) {
    console.warn(`[evaluateAndAwardBadges] App Check token absent pour uid=${context.auth.uid}`);
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const db = getDb();
  const uid = context.auth.uid;
  const userRef = db.collection('users').doc(uid);

  const [
    userDoc,
    foodsSnap,
    fastsSnap,
    activitiesSnap,
    burn500Snap,
    scansSnap,
    friendsCount,
    duelWinsSnap,
    duelCreatorSnap,
    duelOpponentSnap,
    recipesCount,
    photosCount,
    programsSnap,
    waterSnap,
    mealPlansSnap,
    weightsCount,
    goalsDoc,
    existingBadgesSnap
  ] = await Promise.all([
    userRef.get(),
    userRef.collection('foodEntries').get(),
    userRef.collection('fastingSessions').get(),
    userRef.collection('activities').get(),
    userRef.collection('activities').where('caloriesBurned', '>=', 500).limit(1).get(),
    userRef.collection('scannedProducts').get(),
    userRef.collection('friends').count().get(),
    db.collection('challenges').where('winnerUid', '==', uid).get(),
    db.collection('challenges').where('creatorUid', '==', uid).limit(1).get(),
    db.collection('challenges').where('opponentUid', '==', uid).limit(1).get(),
    userRef.collection('customRecipes').count().get(),
    userRef.collection('progressPhotos').count().get(),
    userRef.collection('fastingPrograms').get(),
    userRef.collection('waterEntries').get(),
    userRef.collection('mealPlans').get(),
    userRef.collection('weightEntries').count().get(),
    userRef.collection('goals').doc('currentGoals').get(),
    userRef.collection('badges').get()
  ]);

  if (!userDoc.exists) throw new functions.https.HttpsError('not-found', 'Utilisateur non trouvé.');
  const userData = userDoc.data();
  const streak = userData.loginStreak || 0;

  const foodTotal = foodsSnap.size;
  const foodDaysSet = new Set();
  for (const doc of foodsSnap.docs) {
    const ts = doc.data().timestamp && doc.data().timestamp.toDate ? doc.data().timestamp.toDate() : null;
    if (ts) foodDaysSet.add(ts.toISOString().split('T')[0]);
  }
  const nutritionDaysTotal = foodDaysSet.size;

  const fastTotal = fastsSnap.size;
  let hasWarriorFast = false;
  let hasAutophagyFast = false;
  let totalFastingHours = 0;
  for (const doc of fastsSnap.docs) {
    const dur = Number(doc.data().durationSeconds || 0);
    if (dur >= 72000) hasWarriorFast = true;
    if (dur >= 86400) hasAutophagyFast = true;
    totalFastingHours += dur / 3600;
  }

  const workoutTotal = activitiesSnap.size;
  const hasBurned500 = burn500Snap.size > 0;
  const scanTotal = scansSnap.size;
  let ecoScansCount = 0;
  let nutriACount = 0;
  for (const doc of scansSnap.docs) {
    const s = doc.data();
    const rawEco = String(s.ecoScore || s.rawData?.ecoscore_grade || '').trim().toUpperCase();
    if (rawEco === 'A' || rawEco === 'B') ecoScansCount++;
    const rawNutri = String(s.nutriScore || s.rawData?.nutriscore_grade || '').trim().toUpperCase();
    if (rawNutri === 'A') nutriACount++;
  }
  const friendsTotal = friendsCount.data().count;
  const duelWinsTotal = duelWinsSnap.size;
  const hasDuelWin = duelWinsTotal > 0;
  const hasChallengeJoin = duelCreatorSnap.size > 0 || duelOpponentSnap.size > 0;
  const hasCustomRecipe = recipesCount.data().count > 0;
  const hasProgressPhoto = photosCount.data().count > 0;
  const mealPlansTotal = mealPlansSnap.size;
  const hasFridgeRecipe = mealPlansSnap.docs.some((doc) => {
    const src = String(doc.data().source || '').toLowerCase();
    return src.includes('vide-frigo') || src.includes('fridge');
  });
  const weightsTotal = weightsCount.data().count;

  // Pas max sur une journée (Marche_Auto) + calories totales brûlées
  let maxStepsDay = 0;
  let totalCaloriesBurned = 0;
  for (const doc of activitiesSnap.docs) {
    const d = doc.data();
    totalCaloriesBurned += Number(d.caloriesBurned || 0);
    if (d.activityType === 'Marche_Auto') {
      let steps = 0;
      if (typeof d.steps === 'number' && d.steps > 0) {
        steps = Math.floor(d.steps);
      } else {
        const desc = String(d.description || '').replace(/[\s,.]/g, '');
        const match = /(\d+)(?:pas|steps?|歩|걸음)?/i.exec(desc);
        if (match) steps = parseInt(match[1], 10);
      }
      if (steps > maxStepsDay) maxStepsDay = steps;
    }
  }

  // Jours de jeûne réussis dans les programmes
  let completedProgramDays = 0;
  for (const doc of programsSnap.docs) {
    const entries = doc.data().entries;
    if (Array.isArray(entries)) {
      completedProgramDays += entries.filter((e) => e && (e.status === 'completed' || e.status === 'completedSuccess')).length;
    }
  }

  // Jours d'hydratation atteints
  const targetWater = (goalsDoc.exists && goalsDoc.data().targetWater) ? Number(goalsDoc.data().targetWater) : 2.0;
  const waterByDay = {};
  for (const doc of waterSnap.docs) {
    const d = doc.data();
    const ts = d.timestamp && d.timestamp.toDate ? d.timestamp.toDate() : null;
    if (ts) {
      const key = ts.toISOString().split('T')[0];
      waterByDay[key] = (waterByDay[key] || 0) + Number(d.amount || 0);
    }
  }
  const waterGoalDays = Object.values(waterByDay).filter((total) => total >= targetWater).length;

  // Vérification objectif atteint
  const profileDoc = await userRef.collection('profile').doc('userProfile').get();
  const goalHistory = profileDoc.exists && Array.isArray(profileDoc.data().goalHistory) ? profileDoc.data().goalHistory : [];
  const hasGoalAchieved = goalHistory.some((g) => g && g.status === 'achieved');

  const existingMap = {};
  for (const doc of existingBadgesSnap.docs) {
    existingMap[doc.id] = doc.data();
  }

  const badgeStates = [
    { id: 'first_meal', progress: Math.min(foodTotal, 1), unlocked: foodTotal >= 1 },
    { id: 'water_master', progress: Math.min(waterGoalDays, 5), unlocked: waterGoalDays >= 5 },
    { id: 'custom_recipe', progress: hasCustomRecipe ? 1 : 0, unlocked: hasCustomRecipe },
    { id: 'first_fast', progress: Math.min(fastTotal, 1), unlocked: fastTotal >= 1 },
    { id: 'warrior_fast', progress: hasWarriorFast ? 1 : 0, unlocked: hasWarriorFast },
    { id: 'fasting_streak_5', progress: Math.min(completedProgramDays, 5), unlocked: completedProgramDays >= 5 },
    { id: 'first_workout', progress: Math.min(workoutTotal, 1), unlocked: workoutTotal >= 1 },
    { id: 'step_titan', progress: maxStepsDay >= 10000 ? 1 : 0, unlocked: maxStepsDay >= 10000 },
    { id: 'calorie_burner_500', progress: hasBurned500 ? 1 : 0, unlocked: hasBurned500 },
    { id: 'first_scan', progress: Math.min(scanTotal, 1), unlocked: scanTotal >= 1 },
    { id: 'eco_hero_5', progress: Math.min(ecoScansCount, 5), unlocked: ecoScansCount >= 5 },
    { id: 'streak_3', progress: Math.min(streak, 3), unlocked: streak >= 3 },
    { id: 'streak_7', progress: Math.min(streak, 7), unlocked: streak >= 7 },
    { id: 'streak_30', progress: Math.min(streak, 30), unlocked: streak >= 30 },
    { id: 'goal_achieved', progress: hasGoalAchieved ? 1 : 0, unlocked: hasGoalAchieved },
    { id: 'progress_photo', progress: hasProgressPhoto ? 1 : 0, unlocked: hasProgressPhoto },
    { id: 'social_first_friend', progress: Math.min(friendsTotal, 1), unlocked: friendsTotal >= 1 },
    { id: 'social_challenge_join', progress: hasChallengeJoin ? 1 : 0, unlocked: hasChallengeJoin },
    { id: 'social_duel_win', progress: hasDuelWin ? 1 : 0, unlocked: hasDuelWin },
    { id: 'meal_planner_5', progress: Math.min(mealPlansTotal, 5), unlocked: mealPlansTotal >= 5 },
    { id: 'fridge_chef', progress: hasFridgeRecipe ? 1 : 0, unlocked: hasFridgeRecipe },
    { id: 'fasting_master_10', progress: Math.min(fastTotal, 10), unlocked: fastTotal >= 10 },
    { id: 'workout_streak_5', progress: Math.min(workoutTotal, 5), unlocked: workoutTotal >= 5 },
    { id: 'scan_master_20', progress: Math.min(scanTotal, 20), unlocked: scanTotal >= 20 },
    { id: 'weight_tracker_5', progress: Math.min(weightsTotal, 5), unlocked: weightsTotal >= 5 },
    // Nouveaux badges
    { id: 'hydration_hero_30', progress: Math.min(waterGoalDays, 30), unlocked: waterGoalDays >= 30 },
    { id: 'nutrition_streak_7', progress: Math.min(nutritionDaysTotal, 7), unlocked: nutritionDaysTotal >= 7 },
    { id: 'autophagy_master', progress: hasAutophagyFast ? 1 : 0, unlocked: hasAutophagyFast },
    { id: 'fasting_hours_100', progress: Math.min(Math.floor(totalFastingHours), 100), unlocked: totalFastingHours >= 100 },
    { id: 'calorie_titan_5000', progress: Math.min(Math.floor(totalCaloriesBurned), 5000), unlocked: totalCaloriesBurned >= 5000 },
    { id: 'workout_pro_25', progress: Math.min(workoutTotal, 25), unlocked: workoutTotal >= 25 },
    { id: 'nutri_a_hunter', progress: Math.min(nutriACount, 10), unlocked: nutriACount >= 10 },
    { id: 'streak_60', progress: Math.min(streak, 60), unlocked: streak >= 60 },
    { id: 'social_squad_5', progress: Math.min(friendsTotal, 5), unlocked: friendsTotal >= 5 },
    { id: 'social_duel_champ_3', progress: Math.min(duelWinsTotal, 3), unlocked: duelWinsTotal >= 3 },
  ];

  // Vérification serveur macro_master si non fourni par le client (au moins 1 journée proche des objectifs)
  const targetCals = goalsDoc.exists ? Number(goalsDoc.data().targetCalories || 0) : 0;
  const targetProt = goalsDoc.exists ? Number(goalsDoc.data().targetProteins || 0) : 0;
  let serverMacroMaster = false;
  if (targetCals > 0 && targetProt > 0) {
    const dayTotals = {};
    for (const doc of foodsSnap.docs) {
      const fd = doc.data();
      const ts = fd.timestamp && fd.timestamp.toDate ? fd.timestamp.toDate() : null;
      if (ts) {
        const k = ts.toISOString().split('T')[0];
        if (!dayTotals[k]) dayTotals[k] = { cal: 0, prot: 0 };
        dayTotals[k].cal += Number(fd.calories || 0);
        dayTotals[k].prot += Number(fd.proteins || 0);
      }
    }
    serverMacroMaster = Object.values(dayTotals).some(
      (t) => t.cal >= targetCals * 0.85 && t.cal <= targetCals * 1.15 && t.prot >= targetProt * 0.85
    );
  }
  if (serverMacroMaster) {
    badgeStates.push({ id: 'macro_master', progress: 1, unlocked: true });
  }
  if (Number(userData.cheersSentCount || 0) > 0) {
    badgeStates.push({ id: 'social_cheer', progress: 1, unlocked: true });
  }
  // Vérification serveur du podium (top 3 dans la liste d'amis + utilisateur)
  let serverPodiumAchieved = userData.podiumAchieved === true;
  if (!serverPodiumAchieved && friendsTotal > 0) {
    try {
      const myPub = await db.collection('public_profiles').doc(uid).get();
      const myScore = myPub.exists ? Number(myPub.data().rank_score || 0) : 0;
      if (myScore > 0) {
        const friendsDocs = await userRef.collection('friends').limit(50).get();
        const friendPubs = await Promise.all(
          friendsDocs.docs.map((f) => db.collection('public_profiles').doc(f.id).get())
        );
        let higherCount = 0;
        for (const fp of friendPubs) {
          if (fp.exists && Number(fp.data().rank_score || 0) > myScore) higherCount++;
        }
        if (higherCount < 3) {
          serverPodiumAchieved = true;
          await userRef.set({ podiumAchieved: true }, { merge: true });
        }
      }
    } catch (_) {}
  }
  if (serverPodiumAchieved) {
    badgeStates.push({ id: 'social_podium', progress: 1, unlocked: true });
  }

  const batch = db.batch();
  const newlyAwarded = [];

  for (const b of badgeStates) {
    const existing = existingMap[b.id] || {};
    const alreadyUnlocked = existing.isUnlocked === true;
    const badgeRef = userRef.collection('badges').doc(b.id);

    if (b.unlocked && !alreadyUnlocked) {
      newlyAwarded.push(b.id);
      batch.set(badgeRef, {
        currentProgress: b.progress,
        isUnlocked: true,
        unlockedAt: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });
    } else if (!alreadyUnlocked && b.progress > (existing.currentProgress || 0)) {
      batch.set(badgeRef, {
        currentProgress: b.progress,
        isUnlocked: false,
      }, { merge: true });
    }
  }

  await batch.commit();
  return { success: true, awarded: newlyAwarded };
});

/**
 * Recherche interne d'un utilisateur par pseudo, e-mail ou UID.
 */
async function resolveTargetUser(db, query, requesterUid) {
  let targetUid = null;

  if (query.includes('@')) {
    try {
      const userRecord = await admin.auth().getUserByEmail(query.toLowerCase());
      targetUid = userRecord.uid;
    } catch (_) {
      return null;
    }
  } else {
    const lowerQuery = query.toLowerCase();
    // 0. Recherche prioritaire dans la table d'unicité usernames/{lower}
    const usernameDoc = await db.collection('usernames').doc(lowerQuery).get();
    if (usernameDoc.exists && usernameDoc.data()?.uid) {
      targetUid = usernameDoc.data().uid;
    }
    // 1. Recherche par pseudo (insensible à la casse) dans public_profiles
    if (!targetUid) {
      const pubLowerSnap = await db.collection('public_profiles')
        .where('displayNameLower', '==', lowerQuery)
        .limit(1)
        .get();
      if (!pubLowerSnap.empty) {
        targetUid = pubLowerSnap.docs[0].id;
      }
    }
    // 2. Recherche par pseudo exact dans public_profiles
    if (!targetUid) {
      const pubExactSnap = await db.collection('public_profiles')
        .where('displayName', '==', query)
        .limit(1)
        .get();
      if (!pubExactSnap.empty) {
        targetUid = pubExactSnap.docs[0].id;
      }
    }
    // 3. Recherche par pseudo / prénom dans users
    if (!targetUid) {
      const [userLowerSnap, userNameSnap] = await Promise.all([
        db.collection('users').where('usernameLower', '==', lowerQuery).limit(1).get(),
        db.collection('users').where('displayName', '==', query).limit(1).get(),
      ]);
      if (!userLowerSnap.empty) {
        targetUid = userLowerSnap.docs[0].id;
      } else if (!userNameSnap.empty) {
        targetUid = userNameSnap.docs[0].id;
      }
    }
    // 4. Fallback UID direct
    if (!targetUid) {
      targetUid = query;
    }
  }

  if (!targetUid || targetUid === requesterUid) {
    return null;
  }

  const [blockedByMe, blockedMe, pubDoc, userDoc] = await Promise.all([
    db.collection('users').doc(requesterUid).collection('blocked').doc(targetUid).get(),
    db.collection('users').doc(targetUid).collection('blocked').doc(requesterUid).get(),
    db.collection('public_profiles').doc(targetUid).get(),
    db.collection('users').doc(targetUid).get(),
  ]);

  if (blockedByMe.exists || blockedMe.exists || (!pubDoc.exists && !userDoc.exists)) {
    return null;
  }

  const displayName = (pubDoc.exists && pubDoc.data().displayName) ||
    (userDoc.exists && (userDoc.data().username || userDoc.data().displayName || userDoc.data().firstName)) ||
    'Ami NutriZen';

  return {
    uid: targetUid,
    displayName: String(displayName),
    fcmToken: userDoc.exists ? userDoc.data().fcmToken : null,
  };
}

/**
 * Vérification d'unicité d'un pseudo côté Cloud (appelable avant inscription).
 */
exports.checkUsernameAvailability = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data) => {
    const raw = typeof data?.username === 'string' ? data.username.trim() : '';
    if (!/^[a-zA-Z0-9._-]{3,20}$/.test(raw)) {
      return { available: false, message: 'Le pseudo doit contenir 3 à 20 caractères (lettres, chiffres, ., _, -).' };
    }
    const lower = raw.toLowerCase();
    const db = getDb();
    const [reservedDoc, pubSnap, userSnap] = await Promise.all([
      db.collection('usernames').doc(lower).get(),
      db.collection('public_profiles').where('displayNameLower', '==', lower).limit(1).get(),
      db.collection('users').where('usernameLower', '==', lower).limit(1).get(),
    ]);
    const taken = reservedDoc.exists || !pubSnap.empty || !userSnap.empty;
    return {
      available: !taken,
      message: taken ? 'Ce pseudo est déjà pris.' : 'Pseudo disponible.',
    };
  });

/**
 * Réservation atomique d'un pseudo pour l'utilisateur authentifié.
 */
exports.claimUsername = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    const raw = typeof data?.username === 'string' ? data.username.trim() : '';
    if (!/^[a-zA-Z0-9._-]{3,20}$/.test(raw)) {
      return { success: false, message: 'Le pseudo doit contenir 3 à 20 caractères (lettres, chiffres, ., _, -).' };
    }
    const lower = raw.toLowerCase();
    const uid = context.auth.uid;
    const db = getDb();

    return db.runTransaction(async (tx) => {
      const targetRef = db.collection('usernames').doc(lower);
      const userRef = db.collection('users').doc(uid);
      const [targetDoc, userDoc] = await Promise.all([tx.get(targetRef), tx.get(userRef)]);

      if (targetDoc.exists && targetDoc.data()?.uid !== uid) {
        return { success: false, message: 'Ce pseudo est déjà utilisé par un autre compte.' };
      }

      const oldLower = userDoc.exists ? (userDoc.data()?.usernameLower || null) : null;
      if (oldLower && oldLower !== lower) {
        const oldRef = db.collection('usernames').doc(oldLower);
        const oldDoc = await tx.get(oldRef);
        if (oldDoc.exists && oldDoc.data()?.uid === uid) {
          tx.delete(oldRef);
        }
      }

      tx.set(targetRef, {
        uid,
        username: raw,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.set(userRef, {
        username: raw,
        usernameLower: lower,
        displayName: raw,
      }, { merge: true });
      tx.set(db.collection('public_profiles').doc(uid), {
        displayName: raw,
        displayNameLower: lower,
      }, { merge: true });

      return { success: true, username: raw };
    });
  });

/**
 * Recherche sécurisée d'un utilisateur par pseudo, e-mail ou UID (Point 63 & 65)
 */
exports.findUserByEmailOrUid = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const query = typeof data?.query === 'string' ? data.query.trim() : '';
  if (!query || query.length > 150) {
    throw new functions.https.HttpsError('invalid-argument', 'Requête invalide.');
  }

  const db = getDb();
  const found = await resolveTargetUser(db, query, context.auth.uid);
  if (!found) {
    return { found: false };
  }

  return {
    found: true,
    uid: found.uid,
    displayName: found.displayName,
  };
});

/**
 * Envoie une demande d'ami (avec notification FCM + acceptation/refus côté destinataire).
 */
exports.sendFriendRequest = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);
    const query = typeof data?.query === 'string' ? data.query.trim() : '';
    if (!query || query.length > 150) {
      return { success: false, status: 'invalid', message: 'Veuillez saisir un pseudo ou un e-mail.' };
    }

    const db = getDb();
    const fromUid = context.auth.uid;
    const target = await resolveTargetUser(db, query, fromUid);
    if (!target) {
      return { success: false, status: 'not_found', message: 'Utilisateur introuvable.' };
    }

    const [alreadyFriendDoc, existingReqDoc, reverseReqDoc, senderPubDoc, senderUserDoc] = await Promise.all([
      db.collection('users').doc(fromUid).collection('friends').doc(target.uid).get(),
      db.collection('friend_requests').doc(`${fromUid}_${target.uid}`).get(),
      db.collection('friend_requests').doc(`${target.uid}_${fromUid}`).get(),
      db.collection('public_profiles').doc(fromUid).get(),
      db.collection('users').doc(fromUid).get(),
    ]);

    if (alreadyFriendDoc.exists) {
      return { success: false, status: 'already_friends', message: `Vous êtes déjà ami avec ${target.displayName}.` };
    }
    if (existingReqDoc.exists && existingReqDoc.data()?.status === 'pending') {
      return { success: false, status: 'already_pending', message: `Une demande est déjà en attente pour ${target.displayName}.` };
    }

    const fromName = (senderPubDoc.exists && senderPubDoc.data().displayName) ||
      (senderUserDoc.exists && (senderUserDoc.data().username || senderUserDoc.data().displayName || senderUserDoc.data().firstName)) ||
      'Un utilisateur NutriZen';

    // Si l'autre utilisateur nous avait déjà envoyé une demande, on l'accepte automatiquement !
    if (reverseReqDoc.exists && reverseReqDoc.data()?.status === 'pending') {
      const batch = db.batch();
      batch.set(db.collection('users').doc(fromUid).collection('friends').doc(target.uid), {
        addedAt: admin.firestore.FieldValue.serverTimestamp(),
        displayName: target.displayName,
      }, { merge: true });
      batch.set(db.collection('users').doc(target.uid).collection('friends').doc(fromUid), {
        addedAt: admin.firestore.FieldValue.serverTimestamp(),
        displayName: String(fromName),
      }, { merge: true });
      batch.update(reverseReqDoc.ref, { status: 'accepted', respondedAt: admin.firestore.FieldValue.serverTimestamp() });
      await batch.commit();
      return { success: true, status: 'accepted', message: `${target.displayName} est maintenant votre ami !` };
    }

    await db.collection('friend_requests').doc(`${fromUid}_${target.uid}`).set({
      fromUid,
      fromName: String(fromName),
      toUid: target.uid,
      toName: target.displayName,
      status: 'pending',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    if (target.fcmToken) {
      try {
        await admin.messaging().send({
          token: target.fcmToken,
          notification: {
            title: '👋 Nouvelle demande d\'ami !',
            body: `${fromName} souhaite vous ajouter en ami sur NutriZen.`,
          },
          android: { priority: 'high', notification: { sound: 'default', channelId: 'nutrizen_social_channel' } },
          apns: { payload: { aps: { sound: 'default' } } },
        });
      } catch (err) {
        console.warn('FCM sendFriendRequest ignoré:', err.message);
      }
    }

    return {
      success: true,
      status: 'sent',
      message: `Demande d'ami envoyée à ${target.displayName} !`,
    };
  });

/**
 * Répond à une demande d'ami : accept (ajoute mutuellement), decline ou cancel.
 */
exports.respondFriendRequest = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);
    const requestId = typeof data?.requestId === 'string' ? data.requestId.trim() : '';
    const action = typeof data?.action === 'string' ? data.action.trim() : '';
    if (!requestId || !['accept', 'decline', 'cancel'].includes(action)) {
      throw new functions.https.HttpsError('invalid-argument', 'Paramètres invalides.');
    }

    const db = getDb();
    const uid = context.auth.uid;
    const reqRef = db.collection('friend_requests').doc(requestId);
    const reqDoc = await reqRef.get();
    if (!reqDoc.exists) {
      return { success: false, message: 'Demande introuvable.' };
    }

    const reqData = reqDoc.data();
    if (reqData.status !== 'pending') {
      return { success: false, message: 'Cette demande a déjà été traitée.' };
    }

    if (action === 'cancel') {
      if (reqData.fromUid !== uid) {
        throw new functions.https.HttpsError('permission-denied', 'Action non autorisée.');
      }
      await reqRef.delete();
      return { success: true };
    }

    if (reqData.toUid !== uid) {
      throw new functions.https.HttpsError('permission-denied', 'Seul le destinataire peut répondre.');
    }

    if (action === 'decline') {
      await reqRef.update({
        status: 'declined',
        respondedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return { success: true };
    }

    // action === 'accept' : ajout mutuel atomique des deux amis
    const batch = db.batch();
    batch.set(db.collection('users').doc(reqData.fromUid).collection('friends').doc(reqData.toUid), {
      addedAt: admin.firestore.FieldValue.serverTimestamp(),
      displayName: reqData.toName || 'Ami NutriZen',
    }, { merge: true });
    batch.set(db.collection('users').doc(reqData.toUid).collection('friends').doc(reqData.fromUid), {
      addedAt: admin.firestore.FieldValue.serverTimestamp(),
      displayName: reqData.fromName || 'Ami NutriZen',
    }, { merge: true });
    batch.update(reqRef, {
      status: 'accepted',
      respondedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    await batch.commit();

    // Notification push à l'expéditeur
    try {
      const fromUserDoc = await db.collection('users').doc(reqData.fromUid).get();
      const token = fromUserDoc.exists ? fromUserDoc.data().fcmToken : null;
      if (token) {
        await admin.messaging().send({
          token,
          notification: {
            title: '🤝 Demande d\'ami acceptée !',
            body: `${reqData.toName || 'Votre ami'} a accepté votre demande d'ami.`,
          },
          android: { priority: 'high', notification: { sound: 'default', channelId: 'nutrizen_social_channel' } },
          apns: { payload: { aps: { sound: 'default' } } },
        });
      }
    } catch (_) {}

    return { success: true };
  });

/**
 * Calcul sécurisé côté serveur du score et de la clôture d'un duel (Points 4, 5, 68, 69)
 */
exports.evaluateDuel = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const challengeId = data?.challengeId;
  if (!challengeId || typeof challengeId !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'challengeId requis.');
  }

  const db = getDb();
  const challengeRef = db.collection('challenges').doc(challengeId);
  const challengeDoc = await challengeRef.get();
  if (!challengeDoc.exists) {
    throw new functions.https.HttpsError('not-found', 'Duel introuvable.');
  }

  const c = challengeDoc.data();
  if (c.creatorUid !== context.auth.uid && c.opponentUid !== context.auth.uid) {
    throw new functions.https.HttpsError('permission-denied', 'Accès refusé.');
  }
  if (c.status !== 'active') {
    return { status: c.status, creatorScore: c.creatorScore || 0, opponentScore: c.opponentScore || 0, winnerUid: c.winnerUid || null };
  }

  const calcScore = async (uid) => {
    const startTs = c.startDate;
    const endTs = c.endDate;
    // Pour les pas, on inclut toute la journée de début du duel (évite d'ignorer Marche_Auto créée le matin)
    const startDateObj = startTs && startTs.toDate ? startTs.toDate() : new Date();
    const startOfDayTs = admin.firestore.Timestamp.fromDate(
      new Date(Date.UTC(startDateObj.getUTCFullYear(), startDateObj.getUTCMonth(), startDateObj.getUTCDate()))
    );
    if (c.type === 'steps' || c.type === 'calories') {
      const queryStart = c.type === 'steps' ? startOfDayTs : startTs;
      const snap = await db.collection('users').doc(uid).collection('activities')
        .where('timestamp', '>=', queryStart)
        .where('timestamp', '<=', endTs)
        .get();
      let total = 0;
      for (const doc of snap.docs) {
        const d = doc.data();
        if (c.type === 'steps') {
          if (typeof d.steps === 'number' && d.steps > 0) {
            total += d.steps;
          } else if (d.activityType === 'Marche_Auto') {
            const desc = String(d.description || '').replace(/[\s,.]/g, '');
            const match = /(\d+)(?:pas|steps?|歩|걸음)?/i.exec(desc);
            if (match) total += parseFloat(match[1]) || 0;
          }
        } else {
          total += Number(d.caloriesBurned || 0);
        }
      }
      return total;
    } else if (c.type === 'water') {
      const snap = await db.collection('users').doc(uid).collection('waterEntries')
        .where('timestamp', '>=', startTs)
        .where('timestamp', '<=', endTs)
        .get();
      return snap.docs.reduce((acc, doc) => {
        const d = doc.data();
        const amt = d.amount != null ? Number(d.amount) : null;
        if (amt != null) return acc + (amt <= 15.0 ? amt * 1000.0 : amt);
        return acc + Number(d.amountMl || 0);
      }, 0);
    } else if (c.type === 'fasting') {
      const snap = await db.collection('users').doc(uid).collection('fastingSessions')
        .where('startTime', '>=', startTs)
        .where('startTime', '<=', endTs)
        .get();
      return snap.docs.reduce((acc, doc) => acc + (Number(doc.data().durationSeconds || 0) / 3600.0), 0);
    }
    return 0;
  };

  const [creatorScore, opponentScore] = await Promise.all([
    calcScore(c.creatorUid),
    calcScore(c.opponentUid)
  ]);

  const nowMs = Date.now();
  const endMs = c.endDate.toMillis();

  if (nowMs > endMs) {
    let winnerUid = null;
    if (creatorScore > opponentScore) winnerUid = c.creatorUid;
    else if (opponentScore > creatorScore) winnerUid = c.opponentUid;
    else winnerUid = 'draw';

    let shouldPublishFeed = false;
    await db.runTransaction(async (tx) => {
      const fresh = await tx.get(challengeRef);
      if (!fresh.exists || fresh.data().status !== 'active') return;
      tx.update(challengeRef, {
        status: 'finished',
        creatorScore,
        opponentScore,
        winnerUid,
        feedPublished: true,
      });
      shouldPublishFeed = !fresh.data().feedPublished;
    });

    if (shouldPublishFeed) {
      const winnerName = winnerUid === c.creatorUid ? c.creatorName : (winnerUid === c.opponentUid ? c.opponentName : null);
      const loserName = winnerUid === c.creatorUid ? c.opponentName : c.creatorName;
      const desc = winnerUid === 'draw'
        ? `Match nul entre ${c.creatorName} et ${c.opponentName} (${Math.round(creatorScore)} vs ${Math.round(opponentScore)})`
        : `${winnerName} l'emporte sur ${loserName} (${Math.round(creatorScore)} vs ${Math.round(opponentScore)})`;

      await db.collection('social_feed').add({
        userId: winnerUid === 'draw' ? c.creatorUid : winnerUid,
        displayName: winnerName || c.creatorName || 'Duel',
        badgeTitle: '🏆 Victoire en Duel',
        description: desc,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        likesCount: 0,
      });

      // Notification de fin de duel aux deux participants (Point 69)
      const [u1, u2] = await Promise.all([
        db.collection('users').doc(c.creatorUid).get(),
        db.collection('users').doc(c.opponentUid).get()
      ]);
      for (const u of [u1, u2]) {
        const token = u.exists ? u.data().fcmToken : null;
        if (token) {
          try {
            await admin.messaging().send({
              token,
              notification: {
                title: '🏁 Duel Terminé !',
                body: desc,
              },
              android: { priority: 'high', notification: { channelId: 'nutrizen_social_channel' } }
            });
          } catch (_) { }
        }
      }
    }

    return { status: 'finished', creatorScore, opponentScore, winnerUid };
  }

  await challengeRef.update({ creatorScore, opponentScore });
  return { status: 'active', creatorScore, opponentScore, winnerUid: null };
});

/**
 * Like/Unlike atomique par utilisateur (Points 5 & 67)
 */
exports.toggleFeedLike = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const feedId = data?.feedId;
  if (!feedId || typeof feedId !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'feedId requis.');
  }

  const db = getDb();
  const uid = context.auth.uid;
  const feedRef = db.collection('social_feed').doc(feedId);
  const likeRef = feedRef.collection('likes').doc(uid);

  return db.runTransaction(async (tx) => {
    const [feedDoc, likeDoc] = await Promise.all([tx.get(feedRef), tx.get(likeRef)]);
    if (!feedDoc.exists) {
      throw new functions.https.HttpsError('not-found', 'Publication introuvable.');
    }
    const currentLikes = Math.max(0, Number(feedDoc.data().likesCount || 0));
    if (likeDoc.exists) {
      tx.delete(likeRef);
      const nextLikes = Math.max(0, currentLikes - 1);
      tx.update(feedRef, { likesCount: nextLikes });
      return { isLiked: false, likesCount: nextLikes };
    } else {
      tx.set(likeRef, { createdAt: admin.firestore.FieldValue.serverTimestamp() });
      const nextLikes = currentLikes + 1;
      tx.update(feedRef, { likesCount: nextLikes });
      return { isLiked: true, likesCount: nextLikes };
    }
  });
});

/**
 * Envoi réel d'un encouragement (persisté en Firestore + FCM Push si token dispo) (Point 66)
 */
exports.sendEncouragementPush = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const friendUid = data?.friendUid;
  if (!friendUid || typeof friendUid !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'friendUid requis.');
  }

  const db = getDb();
  const senderUid = context.auth.uid;
  if (friendUid === senderUid) {
    throw new functions.https.HttpsError('invalid-argument', 'Action impossible sur soi-même.');
  }
  const [senderDoc, senderPubDoc, targetDoc, blockedDoc, friendshipDoc] = await Promise.all([
    db.collection('users').doc(senderUid).get(),
    db.collection('public_profiles').doc(senderUid).get(),
    db.collection('users').doc(friendUid).get(),
    db.collection('users').doc(friendUid).collection('blocked').doc(senderUid).get(),
    db.collection('users').doc(friendUid).collection('friends').doc(senderUid).get()
  ]);

  if (blockedDoc.exists || !targetDoc.exists || !friendshipDoc.exists) {
    return { sent: false };
  }

  // Rate-limit anti-spam : 1 encouragement max par ami et par heure
  const rateLimitRef = db.collection('users').doc(senderUid).collection('usageTracking').doc(`cheer_${friendUid}`);
  const rateLimitDoc = await rateLimitRef.get();
  if (rateLimitDoc.exists) {
    const lastSent = rateLimitDoc.data()?.lastSentAt?.toDate ? rateLimitDoc.data().lastSentAt.toDate() : null;
    if (lastSent && (Date.now() - lastSent.getTime()) < 60 * 60 * 1000) {
      return { sent: false, rateLimited: true };
    }
  }
  await Promise.all([
    rateLimitRef.set({ lastSentAt: admin.firestore.FieldValue.serverTimestamp() }, { merge: true }),
    db.collection('users').doc(senderUid).set({
      cheersSentCount: admin.firestore.FieldValue.increment(1),
    }, { merge: true }),
  ]);

  const senderName = (senderPubDoc.exists && senderPubDoc.data().displayName) ||
    (senderDoc.exists && (senderDoc.data().username || senderDoc.data().displayName || senderDoc.data().firstName)) ||
    'Un ami';

  // Toujours persister l'encouragement dans Firestore (même si l'ami n'a pas activé les notifs push)
  await db.collection('users').doc(friendUid).collection('encouragements').add({
    fromUid: senderUid,
    fromName: String(senderName),
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const fcmToken = targetDoc.data().fcmToken;
  let pushDelivered = false;
  if (fcmToken) {
    try {
      await admin.messaging().send({
        token: fcmToken,
        notification: {
          title: '💪 Encouragement reçu !',
          body: `${senderName} vous envoie de la force pour vos objectifs !`,
        },
        android: { priority: 'high', notification: { sound: 'default', channelId: 'nutrizen_social_channel' } },
        apns: { payload: { aps: { sound: 'default' } } }
      });
      pushDelivered = true;
    } catch (err) {
      console.warn('Erreur sendEncouragementPush FCM (encouragement tout de même enregistré):', err.message);
    }
  }
  return { sent: true, pushDelivered };
});

/**
 * Traduction multilingue cachée des recettes TheMealDB (sans consommer le quota IA utilisateur).
 * Supporte toutes les langues de l'application (fr, es, de, it, pt, nl, pl, ro, cs, da, el, fi, no, sv, ja, ko).
 */
exports.translateRecipesFr = functions
  .runWith({ timeoutSeconds: 60, memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);
    const meals = Array.isArray(data?.meals) ? data.meals.slice(0, 8) : [];
    if (meals.length === 0) return { meals: [] };

    // Rate-limit quotidien anti-abus API SiliconFlow (max 40 lots / jour / utilisateur)
    const dbRate = getDb();
    const todayKey = new Date().toISOString().split('T')[0];
    const transUsageRef = dbRate.collection('users').doc(context.auth.uid).collection('usageTracking').doc(`recipe_trans_${todayKey}`);
    const transUsageDoc = await transUsageRef.get();
    const transCount = transUsageDoc.exists ? Number(transUsageDoc.data()?.count || 0) : 0;
    if (transCount >= 40) {
      return { meals };
    }
    await transUsageRef.set({ count: admin.firestore.FieldValue.increment(1) }, { merge: true });

    const supportedLangs = {
      fr: 'French (Français)',
      es: 'Spanish (Español)',
      de: 'German (Deutsch)',
      it: 'Italian (Italiano)',
      pt: 'Portuguese (Português)',
      nl: 'Dutch (Nederlands)',
      pl: 'Polish (Polski)',
      ro: 'Romanian (Română)',
      cs: 'Czech (Čeština)',
      da: 'Danish (Dansk)',
      el: 'Greek (Ελληνικά)',
      fi: 'Finnish (Suomi)',
      no: 'Norwegian (Norsk)',
      sv: 'Swedish (Svenska)',
      ja: 'Japanese (日本語)',
      ko: 'Korean (한국어)',
    };
    const rawLang = typeof data?.targetLang === 'string' ? data.targetLang.trim().toLowerCase().slice(0, 2) : 'fr';
    if (rawLang === 'en' || !supportedLangs[rawLang]) {
      return { meals };
    }
    const targetLangLabel = supportedLangs[rawLang];
    const cacheDocIdFor = (id) => (rawLang === 'fr' ? id : `${rawLang}_${id}`);

    const db = getDb();
    const rawKey = process.env.SILICONFLOW_API_KEY;
    const apiKey = rawKey ? rawKey.trim() : null;

    // 1. Vérifier le cache Firestore en parallèle
    const cacheDocs = await Promise.all(
      meals.map((m) => {
        const id = String(m?.idMeal || '').trim();
        return id ? db.collection('recipe_translations_fr').doc(cacheDocIdFor(id)).get() : Promise.resolve(null);
      })
    );

    const resultsById = {};
    const toTranslate = [];
    for (let i = 0; i < meals.length; i++) {
      const m = meals[i];
      const id = String(m?.idMeal || '').trim();
      const cached = cacheDocs[i];
      if (id && cached && cached.exists) {
        resultsById[id] = { idMeal: id, ...cached.data() };
      } else if (id) {
        toTranslate.push({
          idMeal: id,
          strMeal: String(m.strMeal || '').slice(0, 140),
          strCategory: String(m.strCategory || '').slice(0, 60),
          strArea: String(m.strArea || '').slice(0, 60),
          strInstructions: String(m.strInstructions || '').slice(0, 2200),
          ingredients: Array.isArray(m.ingredients) ? m.ingredients.slice(0, 20).map((x) => String(x).slice(0, 100)) : [],
        });
      }
    }

    // 2. Traduire en lot unique les recettes non cachées
    if (toTranslate.length > 0 && apiKey) {
      try {
        const prompt = `Translate these cooking recipes naturally and accurately into ${targetLangLabel} (titles, categories, cuisines/areas, ingredients with adapted units, and step-by-step instructions).
Respond ONLY in strict JSON: {"meals": [{"idMeal": "...", "strMeal": "...", "strCategory": "...", "strArea": "...", "strInstructions": "...", "ingredients": ["..."]}]}

Recipes to translate:
${JSON.stringify(toTranslate)}`;

        const resp = await fetch('https://api.siliconflow.com/v1/chat/completions', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${apiKey}`,
          },
          body: JSON.stringify({
            model: 'Qwen/Qwen2.5-7B-Instruct',
            messages: [
              { role: 'system', content: `You are a professional culinary translator translating into ${targetLangLabel}. Respond ONLY in valid JSON.` },
              { role: 'user', content: prompt },
            ],
            temperature: 0.2,
            max_tokens: 4096,
            response_format: { type: 'json_object' },
          }),
        });

        if (resp.ok) {
          const parsed = await resp.json();
          const content = parsed?.choices?.[0]?.message?.content;
          if (content) {
            const decoded = JSON.parse(content);
            const translatedArr = Array.isArray(decoded?.meals) ? decoded.meals : [];
            const batch = db.batch();
            for (const tr of translatedArr) {
              if (!tr || !tr.idMeal) continue;
              const id = String(tr.idMeal);
              const payload = {
                lang: rawLang,
                strMeal: String(tr.strMeal || ''),
                strCategory: String(tr.strCategory || ''),
                strArea: String(tr.strArea || ''),
                strInstructions: String(tr.strInstructions || ''),
                ingredients: Array.isArray(tr.ingredients) ? tr.ingredients.map(String) : [],
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              };
              resultsById[id] = { idMeal: id, ...payload };
              batch.set(db.collection('recipe_translations_fr').doc(cacheDocIdFor(id)), payload, { merge: true });
            }
            await batch.commit();
          }
        }
      } catch (err) {
        console.warn(`[translateRecipesFr:${rawLang}] Erreur traduction lot:`, err.message);
      }
    }

    const finalMeals = meals.map((m) => {
      const id = String(m?.idMeal || '').trim();
      return resultsById[id] || m;
    });

    return { meals: finalMeals };
  });

/**
 * Traduction multilingue cachée de la bibliothèque d'exercices (noms + instructions).
 * Ne consomme pas le quota IA utilisateur et met en cache globalement dans exercise_translations/{lang}_{id}.
 */
exports.translateExercises = functions
  .runWith({ timeoutSeconds: 60, memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);
    const items = Array.isArray(data?.exercises) ? data.exercises.slice(0, 20) : [];
    if (items.length === 0) return { exercises: [] };

    const supportedLangs = {
      fr: 'French (Français)',
      es: 'Spanish (Español)',
      de: 'German (Deutsch)',
      it: 'Italian (Italiano)',
      pt: 'Portuguese (Português)',
      nl: 'Dutch (Nederlands)',
      pl: 'Polish (Polski)',
      ro: 'Romanian (Română)',
      cs: 'Czech (Čeština)',
      da: 'Danish (Dansk)',
      el: 'Greek (Ελληνικά)',
      fi: 'Finnish (Suomi)',
      no: 'Norwegian (Norsk)',
      sv: 'Swedish (Svenska)',
      ja: 'Japanese (日本語)',
      ko: 'Korean (한국어)',
    };
    const rawLang = typeof data?.targetLang === 'string' ? data.targetLang.trim().toLowerCase().slice(0, 2) : 'fr';
    if (rawLang === 'en' || !supportedLangs[rawLang]) {
      return { exercises: items };
    }
    const targetLangLabel = supportedLangs[rawLang];
    const includeInstructions = data?.includeInstructions === true;
    const cacheDocIdFor = (id) => `${rawLang}_${String(id).replace(/[^a-zA-Z0-9_-]/g, '_')}`;

    const db = getDb();
    const rawKey = process.env.SILICONFLOW_API_KEY;
    const apiKey = rawKey ? rawKey.trim() : null;

    // 1. Vérifier le cache Firestore en parallèle
    const cacheDocs = await Promise.all(
      items.map((ex) => {
        const id = String(ex?.id || '').trim();
        return id ? db.collection('exercise_translations').doc(cacheDocIdFor(id)).get() : Promise.resolve(null);
      })
    );

    const resultsById = {};
    const toTranslate = [];
    for (let i = 0; i < items.length; i++) {
      const ex = items[i];
      const id = String(ex?.id || '').trim();
      const cached = cacheDocs[i];
      const cachedData = cached && cached.exists ? cached.data() : null;
      const hasCachedName = Boolean(cachedData && cachedData.name);
      const hasCachedInstructions = Boolean(
        cachedData && Array.isArray(cachedData.instructions) && cachedData.instructions.length > 0
      );
      if (id && hasCachedName && (!includeInstructions || hasCachedInstructions)) {
        resultsById[id] = {
          id,
          name: cachedData.name,
          instructions: Array.isArray(cachedData.instructions) ? cachedData.instructions : [],
        };
      } else if (id) {
        toTranslate.push({
          id,
          name: String(ex.name || '').slice(0, 140),
          ...(includeInstructions && Array.isArray(ex.instructions)
            ? { instructions: ex.instructions.slice(0, 12).map((s) => String(s).slice(0, 320)) }
            : {}),
        });
      }
    }

    // 2. Traduire en lot unique les exercices non encore en cache (avec rate-limit anti-abus)
    if (toTranslate.length > 0 && apiKey) {
      const todayKey = new Date().toISOString().split('T')[0];
      const usageRef = db.collection('users').doc(context.auth.uid).collection('usageTracking').doc(`exercise_trans_${todayKey}`);
      const usageDoc = await usageRef.get();
      const count = usageDoc.exists ? Number(usageDoc.data()?.count || 0) : 0;

      if (count < 80) {
        await usageRef.set({ count: admin.firestore.FieldValue.increment(1) }, { merge: true });
        try {
          const prompt = includeInstructions
            ? `Translate these fitness exercise names and step-by-step instructions naturally and accurately into ${targetLangLabel} using standard fitness terminology.
Respond ONLY in strict JSON: {"exercises": [{"id": "...", "name": "...", "instructions": ["..."]}]}

Exercises to translate:
${JSON.stringify(toTranslate)}`
            : `Translate these fitness exercise names naturally and accurately into ${targetLangLabel} using standard fitness terminology.
Respond ONLY in strict JSON: {"exercises": [{"id": "...", "name": "..."}]}

Exercises to translate:
${JSON.stringify(toTranslate)}`;

          const resp = await fetch('https://api.siliconflow.com/v1/chat/completions', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': `Bearer ${apiKey}`,
            },
            body: JSON.stringify({
              model: 'Qwen/Qwen2.5-7B-Instruct',
              messages: [
                { role: 'system', content: `You are a professional fitness and sports coach translating exercise names and instructions into ${targetLangLabel}. Respond ONLY in valid JSON.` },
                { role: 'user', content: prompt },
              ],
              temperature: 0.2,
              max_tokens: 4096,
              response_format: { type: 'json_object' },
            }),
          });

          if (resp.ok) {
            const parsed = await resp.json();
            const content = parsed?.choices?.[0]?.message?.content;
            if (content) {
              const decoded = JSON.parse(content);
              const translatedArr = Array.isArray(decoded?.exercises) ? decoded.exercises : [];
              const batch = db.batch();
              for (const tr of translatedArr) {
                if (!tr || !tr.id) continue;
                const id = String(tr.id);
                const payload = {
                  lang: rawLang,
                  name: String(tr.name || ''),
                  updatedAt: admin.firestore.FieldValue.serverTimestamp(),
                };
                if (Array.isArray(tr.instructions) && tr.instructions.length > 0) {
                  payload.instructions = tr.instructions.map(String);
                }
                resultsById[id] = {
                  id,
                  name: payload.name,
                  instructions: payload.instructions || [],
                };
                batch.set(db.collection('exercise_translations').doc(cacheDocIdFor(id)), payload, { merge: true });
              }
              await batch.commit();
            }
          }
        } catch (err) {
          console.warn(`[translateExercises:${rawLang}] Erreur traduction lot:`, err.message);
        }
      }
    }

    const finalExercises = items.map((ex) => {
      const id = String(ex?.id || '').trim();
      return resultsById[id] || { id, name: ex?.name || '', instructions: ex?.instructions || [] };
    });

    return { exercises: finalExercises };
  });

/**
 * Calcul sécurisé côté serveur du score de classement (anti-triche).
 * Lit directement les collections privées de l'utilisateur et applique des plafonds anti-abus.
 */
exports.computeAndPublishRanking = functions
  .runWith({ memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);

    const db = getDb();
    const uid = context.auth.uid;
    const userRef = db.collection('users').doc(uid);

    const now = new Date();
    const todayStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
    const sevenDaysAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const thirtyDaysAgo = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);

    const [
      userDoc,
      profileDoc,
      goalsDoc,
      badgesSnap,
      foodsSnap,
      waterSnap,
      activitiesSnap,
      fastsSnap,
      weightsSnap,
      scansSnap,
      usageSnap,
      historySnap,
    ] = await Promise.all([
      userRef.get(),
      userRef.collection('profile').doc('userProfile').get(),
      userRef.collection('goals').doc('currentGoals').get(),
      userRef.collection('badges').where('isUnlocked', '==', true).get(),
      userRef.collection('foodEntries').where('timestamp', '>=', admin.firestore.Timestamp.fromDate(sevenDaysAgo)).get(),
      userRef.collection('waterEntries').where('timestamp', '>=', admin.firestore.Timestamp.fromDate(todayStart)).get(),
      userRef.collection('activities').where('timestamp', '>=', admin.firestore.Timestamp.fromDate(sevenDaysAgo)).get(),
      userRef.collection('fastingSessions').where('startTime', '>=', admin.firestore.Timestamp.fromDate(thirtyDaysAgo)).get(),
      userRef.collection('weightEntries').orderBy('date', 'desc').limit(10).get(),
      userRef.collection('scannedProducts').where('scannedDate', '>=', admin.firestore.Timestamp.fromDate(thirtyDaysAgo)).get(),
      userRef.collection('usageTracking').limit(30).get(),
      userRef.collection('scoreHistory').orderBy('date', 'desc').limit(10).get(),
    ]);

    const userData = userDoc.exists ? (userDoc.data() || {}) : {};
    const profileData = profileDoc.exists ? (profileDoc.data() || {}) : {};
    const goalsData = goalsDoc.exists ? (goalsDoc.data() || {}) : {};

    // 1. Identité publique
    const rawDisplayName = (userData.username || profileData.username || userData.displayName || profileData.displayName ||
      `${profileData.firstName || ''} ${profileData.lastName || ''}`.trim() || 'Utilisateur NutriZen').toString().trim();
    const countryCode = String(profileData.countryCode || data?.countryCode || 'FR').toUpperCase().slice(0, 2);

    // 2. Nutrition (plafonnée à 4 repas distincts/jour, adhérence sur les 7 derniers jours)
    const targetCals = Math.max(1200, Number(goalsData.targetCalories || 2000));
    const foodByDay = {};
    let totalMealsCapped = 0;
    for (const doc of foodsSnap.docs) {
      const f = doc.data();
      const ts = f.timestamp && f.timestamp.toDate ? f.timestamp.toDate() : null;
      if (!ts) continue;
      const dayKey = ts.toISOString().split('T')[0];
      if (!foodByDay[dayKey]) foodByDay[dayKey] = { cal: 0, count: 0 };
      if (foodByDay[dayKey].count < 4) {
        foodByDay[dayKey].cal += Math.min(2500, Math.max(0, Number(f.calories || 0)));
        foodByDay[dayKey].count += 1;
        totalMealsCapped += 1;
      }
    }
    const foodDays = Object.values(foodByDay);
    let nutritionAdherence = 0;
    if (foodDays.length > 0) {
      const sumAdh = foodDays.reduce((acc, d) => {
        const diffRatio = Math.abs(d.cal - targetCals) / targetCals;
        return acc + Math.max(0, (1 - diffRatio) * 100);
      }, 0);
      nutritionAdherence = sumAdh / foodDays.length;
    }
    const nutrition = Math.min(100, nutritionAdherence) * 1.0 + Math.min(10, totalMealsCapped) * 5.0;

    // 3. Hydratation du jour (plafonnée à 100% de l'objectif)
    const targetWater = Math.max(1.0, Math.min(5.0, Number(goalsData.targetWater || 2.0)));
    const waterToday = waterSnap.docs.reduce((acc, d) => acc + Math.min(1.0, Math.max(0, Number(d.data().amount || 0))), 0);
    const waterAdherence = Math.min(100, (waterToday / targetWater) * 100);
    const hydration = waterAdherence * 0.5;

    // 4. Activité (privilégie Marche_Auto vérifiée + plafonne activités manuelles à 1/jour & 1200 kcal/séance)
    let weeklyKcal = 0;
    let todaySteps = 0;
    let verifiedWorkouts = 0;
    const manualByDay = new Set();
    for (const doc of activitiesSnap.docs) {
      const a = doc.data();
      const ts = a.timestamp && a.timestamp.toDate ? a.timestamp.toDate() : null;
      const dayKey = ts ? ts.toISOString().split('T')[0] : '';
      const isToday = ts && ts >= todayStart;

      if (a.activityType === 'Marche_Auto') {
        const steps = typeof a.steps === 'number' ? Math.min(40000, Math.max(0, Math.floor(a.steps))) : 0;
        if (isToday && steps > todaySteps) todaySteps = steps;
        weeklyKcal += Math.min(1600, steps * 0.04);
      } else {
        // Plafond anti-abus : max 1 séance manuelle comptabilisée par jour et max 1200 kcal/séance
        if (dayKey && !manualByDay.has(dayKey)) {
          manualByDay.add(dayKey);
          weeklyKcal += Math.min(1200, Math.max(0, Number(a.caloriesBurned || 0)));
          verifiedWorkouts += 1;
        }
      }
    }
    weeklyKcal = Math.min(15000, weeklyKcal);
    const activity = Math.min(30, weeklyKcal / 500) + Math.min(1, todaySteps / 10000) * 20 + Math.min(10, verifiedWorkouts) * 5;

    // 5. Jeûne (30 derniers jours, durées réalistes >= 12h)
    let validFasts = 0;
    let fastSuccess = 0;
    for (const doc of fastsSnap.docs) {
      const f = doc.data();
      const dur = Number(f.durationSeconds || 0);
      const target = Number(f.targetDurationSeconds || 57600);
      if (dur >= 12 * 3600 && dur <= 72 * 3600) {
        validFasts += 1;
        if (dur >= target * 0.9) fastSuccess += 1;
      }
    }
    const fastingAdherence = validFasts > 0 ? (fastSuccess / validFasts) * 100 : 0;
    const fasting = Math.min(5, validFasts) * 5 + Math.min(100, fastingAdherence) * 0.25;

    // 6. Objectif de poids (basé sur historique réel de pesées)
    const goalType = String(goalsData.weightGoalType || 'maintain');
    const targetWeight = Math.min(300, Math.max(20, Number(goalsData.targetWeight || profileData.weight || 70)));
    const latestWeight = weightsSnap.docs.length > 0
      ? Math.min(300, Math.max(20, Number(weightsSnap.docs[0].data().weight || profileData.weight || 70)))
      : Math.min(300, Math.max(20, Number(profileData.weight || 70)));
    const oldestWeight = weightsSnap.docs.length > 1
      ? Math.min(300, Math.max(20, Number(weightsSnap.docs[weightsSnap.docs.length - 1].data().weight || latestWeight)))
      : latestWeight;
    const weightDelta = latestWeight - oldestWeight;

    let goalProgress = 0;
    if (goalType === 'maintain') {
      const diff = Math.abs(latestWeight - targetWeight);
      goalProgress = Math.max(0, 100 - diff * 15);
    } else {
      const totalToChange = Math.abs(oldestWeight - targetWeight);
      const remaining = Math.abs(latestWeight - targetWeight);
      if (remaining <= 0.3) {
        goalProgress = 100;
      } else if (totalToChange > 0.1) {
        goalProgress = Math.max(0, Math.min(100, (1 - remaining / totalToChange) * 100));
      }
    }
    const goal = Math.min(100, goalProgress) * 1.0;

    // 7. Engagement (100% vérifié côté serveur : streak + badges + IA/scans)
    const streak = Math.min(365, Math.max(0, Number(userData.loginStreak || 0)));
    const badgesUnlocked = Math.min(100, badgesSnap.size);
    const scansCount = Math.min(100, scansSnap.size);
    let aiAnalyses = 0;
    for (const doc of usageSnap.docs) {
      const u = doc.data();
      aiAnalyses += Number(u.ai_api_calls || 0) + Number(u.photo_analysis_ia || 0);
    }
    aiAnalyses = Math.min(100, aiAnalyses);
    const engagement = Math.min(60, streak) * 2.0 + Math.min(50, badgesUnlocked) * 1.0 +
      Math.min(10, aiAnalyses) * 2.0 + Math.min(10, scansCount) * 1.0;

    // 8. Eco-Score (scans récents)
    let ecoScore = 50;
    if (scansSnap.size > 0) {
      const gradeMap = { A: 100, B: 80, C: 60, D: 40, E: 20 };
      let sumEco = 0;
      let countEco = 0;
      for (const doc of scansSnap.docs) {
        const g = String(doc.data().nutriScore || '').toUpperCase();
        if (gradeMap[g]) {
          sumEco += gradeMap[g];
          countEco += 1;
        }
      }
      if (countEco > 0) ecoScore = sumEco / countEco;
    }
    const eco = Math.min(100, ecoScore) * 0.3;

    const round1 = (n) => Math.round(n * 10) / 10;
    const breakdown = {
      nutrition: round1(nutrition),
      hydration: round1(hydration),
      activity: round1(activity),
      fasting: round1(fasting),
      goal: round1(goal),
      engagement: round1(engagement),
      eco: round1(eco),
    };
    const score = Math.min(700, Math.max(0, round1(
      breakdown.nutrition + breakdown.hydration + breakdown.activity +
      breakdown.fasting + breakdown.goal + breakdown.engagement + breakdown.eco
    )));

    // 9. Évolutions sur 7 jours
    let evoScore = null;
    let evoWeight = null;
    let evoActivity = null;
    let evoNutrition = null;
    for (const doc of historySnap.docs) {
      const h = doc.data();
      const d = h.date && h.date.toDate ? h.date.toDate() : null;
      if (d && d < sevenDaysAgo) {
        if (Number(h.score || 0) > 0) evoScore = ((score - Number(h.score)) / Number(h.score)) * 100;
        if (Number(h.weight || 0) > 0) {
          evoWeight = ((latestWeight - Number(h.weight)) / Number(h.weight)) * 100;
          if (goalType === 'lose') evoWeight = -evoWeight;
        }
        if (Number(h.activity || 0) > 0) evoActivity = ((breakdown.activity - Number(h.activity)) / Number(h.activity)) * 100;
        if (Number(h.nutrition || 0) > 0) evoNutrition = ((breakdown.nutrition - Number(h.nutrition)) / Number(h.nutrition)) * 100;
        break;
      }
    }

    const todayDocId = todayStart.toISOString().split('T')[0];
    const pubPayload = {
      displayName: rawDisplayName,
      displayNameLower: rawDisplayName.toLowerCase(),
      countryCode,
      ...(profileData.photoUrl ? { photoUrl: profileData.photoUrl } : {}),
      ...(typeof data?.privacyFriends === 'boolean' ? { privacyFriends: data.privacyFriends } : {}),
      ...(typeof data?.privacyWorld === 'boolean' ? { privacyWorld: data.privacyWorld } : {}),
      rank_score: score,
      rank_breakdown: breakdown,
      rank_streak: streak,
      rank_badges: badgesUnlocked,
      rank_goalProgress: round1(goalProgress),
      rank_weeklyKcal: round1(weeklyKcal),
      rank_steps: todaySteps,
      rank_goalType: goalType,
      rank_weightDelta: round1(Math.max(-50, Math.min(50, weightDelta))),
      rank_currentWeight: round1(latestWeight),
      rank_waterAdherence: round1(waterAdherence),
      rank_mealsLogged: Math.min(50, totalMealsCapped),
      rank_fastingSessions: Math.min(50, validFasts),
      rank_aiAnalyses: aiAnalyses,
      evo_score: evoScore,
      evo_weight: evoWeight,
      evo_activity: evoActivity,
      evo_nutrition: evoNutrition,
      rank_lastActive: admin.firestore.FieldValue.serverTimestamp(),
    };

    await Promise.all([
      db.collection('public_profiles').doc(uid).set(pubPayload, { merge: true }),
      userRef.collection('scoreHistory').doc(todayDocId).set({
        date: admin.firestore.FieldValue.serverTimestamp(),
        score,
        weight: latestWeight,
        ...breakdown,
      }),
    ]);

    return { success: true, score, breakdown };
  });

exports.onChallengeCreated = functions.firestore
  .document('challenges/{challengeId}')
  .onCreate(async (snap, context) => {
    const data = snap.data();
    if (!data) return null;
    const opponentUid = data.opponentUid;
    const creatorName = data.creatorName || 'Un ami';
    const typeLabel = data.type || 'Défi';

    const db = admin.firestore();
    const userDoc = await db.collection('users').doc(opponentUid).get();
    const fcmToken = userDoc.exists ? userDoc.data().fcmToken : null;

    if (!fcmToken) return null;

    const message = {
      token: fcmToken,
      notification: {
        title: '⚔️ Nouveau Duel Reçu !',
        body: `${creatorName} vous défie sur une épreuve de ${typeLabel} ! Acceptez-vous ?`,
      },
      data: {
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
        challengeId: context.params.challengeId,
        type: 'challenge_received',
      },
      android: {
        priority: 'high',
        notification: {
          sound: 'default',
          channelId: 'nutrizen_social_channel'
        }
      },
      apns: {
        payload: {
          aps: {
            sound: 'default'
          }
        }
      }
    };

    try {
      await admin.messaging().send(message);
    } catch (err) {
      console.error('Erreur envoi notification FCM:', err);
      if (err.code === 'messaging/invalid-registration-token' ||
        err.code === 'messaging/registration-token-not-registered') {
        await db.collection('users').doc(opponentUid).update({
          fcmToken: admin.firestore.FieldValue.delete()
        });
      }
    }
    return null;
  });

exports.onChallengeStatusUpdated = functions.firestore
  .document('challenges/{challengeId}')
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    if (!before || !after) return null;

    if (before.status === 'pending' && after.status === 'active') {
      const creatorUid = after.creatorUid;
      const opponentName = after.opponentName || 'Votre ami';

      const db = admin.firestore();
      const userDoc = await db.collection('users').doc(creatorUid).get();
      const fcmToken = userDoc.exists ? userDoc.data().fcmToken : null;

      if (!fcmToken) return null;

      const message = {
        token: fcmToken,
        notification: {
          title: '🔥 Duel Accepté !',
          body: `${opponentName} a accepté votre défi. Que le meilleur gagne !`,
        },
        android: {
          priority: 'high',
          notification: {
            sound: 'default',
            channelId: 'nutrizen_social_channel'
          }
        },
        apns: {
          payload: {
            aps: {
              sound: 'default'
            }
          }
        }
      };

      try {
        await admin.messaging().send(message);
      } catch (err) {
        console.error('Erreur envoi FCM acceptation:', err);
        if (err.code === 'messaging/invalid-registration-token' ||
          err.code === 'messaging/registration-token-not-registered') {
          await db.collection('users').doc(creatorUid).update({
            fcmToken: admin.firestore.FieldValue.delete()
          });
        }
      }
    }
    return null;
  });

/**
 * Webhook RevenueCat : synchronise automatiquement les statuts VIP (Point 7 & 10)
 */
exports.revenueCatWebhook = functions.https.onRequest(async (req, res) => {
  const authHeader = String(req.headers['authorization'] || '').trim().replace(/^Bearer\s+/i, '').trim();
  const expectedSecret = String(process.env.REVENUECAT_WEBHOOK_SECRET || '').trim().replace(/^Bearer\s+/i, '').trim();

  if (!expectedSecret) {
    console.error("Variable REVENUECAT_WEBHOOK_SECRET manquante.");
    return res.status(500).send("Configuration serveur manquante.");
  }

  const authBuffer = Buffer.from(authHeader);
  const expectedBuffer = Buffer.from(expectedSecret);

  if (authBuffer.length !== expectedBuffer.length || !crypto.timingSafeEqual(authBuffer, expectedBuffer)) {
    console.warn("Tentative d'accès non autorisée au webhook RevenueCat.");
    return res.status(401).send("Non autorisé.");
  }

  const event = req.body && req.body.event;
  if (!event) {
    return res.status(400).send("Aucun événement reçu.");
  }

  // Résolution de l'UID Firebase (ignorer $RCAnonymousID sauf si un alias valide existe)
  let appUserId = event.app_user_id;
  if (!appUserId || appUserId.startsWith('$RCAnonymousID')) {
    const aliases = Array.isArray(event.aliases) ? event.aliases : [];
    const validAlias = aliases.find((a) => typeof a === 'string' && !a.startsWith('$RCAnonymousID'));
    if (!validAlias) {
      return res.status(200).json({ received: true, ignored: 'anonymous_user' });
    }
    appUserId = validAlias;
  }

  const eventType = event.type;
  const productId = event.product_id || '';
  const eventTimestampMs = Number(event.event_timestamp_ms || 0);
  const expirationAtMs = event.expiration_at_ms ? Number(event.expiration_at_ms) : null;

  let planType = 'unknown';
  if (productId.includes('yearly') || productId.includes('annual')) {
    planType = 'yearly';
  } else if (productId.includes('monthly')) {
    planType = 'monthly';
  }

  const isPremiumActive = [
    'INITIAL_PURCHASE',
    'RENEWAL',
    'NON_RENEWING_PURCHASE',
    'PRODUCT_CHANGE',
    'UNCANCELLATION'
  ].includes(eventType);

  const isExpired = eventType === 'EXPIRATION' ||
    (eventType === 'CANCELLATION' && expirationAtMs !== null && expirationAtMs <= Date.now());

  const db = getDb();
  const subRef = db.collection('users').doc(appUserId).collection('subscription').doc('status');

  try {
    // Vérifier l'ordre chronologique des événements
    const existingSnap = await subRef.get();
    const existingTs = existingSnap.exists ? Number(existingSnap.data().lastEventTimestampMs || 0) : 0;
    if (eventTimestampMs > 0 && existingTs > 0 && eventTimestampMs < existingTs) {
      return res.status(200).json({ received: true, ignored: 'stale_event' });
    }

    // Vérifier que l'utilisateur Auth existe pour éviter des retries 500
    let userRecord = null;
    try {
      userRecord = await admin.auth().getUser(appUserId);
    } catch (authErr) {
      if (authErr.code === 'auth/user-not-found') {
        console.warn(`Webhook RevenueCat: utilisateur ${appUserId} introuvable dans Auth.`);
        return res.status(200).json({ received: true, ignored: 'user_not_found' });
      }
      throw authErr;
    }

    const currentClaims = userRecord.customClaims || {};

    if (isPremiumActive) {
      await subRef.set({
        isPremium: true,
        willRenew: true,
        billingIssue: false,
        planType: planType,
        productId: productId,
        lastEventTimestampMs: eventTimestampMs || Date.now(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        expirationDate: expirationAtMs ? admin.firestore.Timestamp.fromMillis(expirationAtMs) : null,
      }, { merge: true });

      await admin.auth().setCustomUserClaims(appUserId, { ...currentClaims, isPremium: true });
      console.log(`Utilisateur ${appUserId} activé en VIP (${planType}).`);
    } else if (eventType === 'CANCELLATION' && !isExpired) {
      // L'utilisateur a annulé le renouvellement auto mais reste Premium jusqu'à expirationDate
      await subRef.set({
        willRenew: false,
        lastEventTimestampMs: eventTimestampMs || Date.now(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        expirationDate: expirationAtMs ? admin.firestore.Timestamp.fromMillis(expirationAtMs) : null,
      }, { merge: true });
    } else if (eventType === 'BILLING_ISSUE') {
      // Ne pas révoquer immédiatement pendant la période de grâce
      await subRef.set({
        billingIssue: true,
        lastEventTimestampMs: eventTimestampMs || Date.now(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    } else if (isExpired) {
      await subRef.set({
        isPremium: false,
        willRenew: false,
        planType: 'none',
        lastEventTimestampMs: eventTimestampMs || Date.now(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });

      const nextClaims = { ...currentClaims };
      delete nextClaims.isPremium;
      await admin.auth().setCustomUserClaims(appUserId, nextClaims);
      console.log(`Statut VIP révoqué pour l'utilisateur ${appUserId}.`);
    }

    return res.status(200).json({ received: true });
  } catch (error) {
    console.error("Erreur traitement Webhook RevenueCat :", error);
    return res.status(500).send(error.message);
  }
});

// =========================================================================
// EMAILS TRANSACTIONNELS VIA BREVO HTTP API (Mot de passe oublié & Vérification)
// =========================================================================
exports.sendPasswordResetEmailBrevo = onCallV2({
  cors: true,
  maxInstances: 10,
  secrets: [BREVO_API_KEY],
}, async (request) => {
  const email = String(request.data?.email || '').trim().toLowerCase().slice(0, 254);
  if (!email || !email.includes('@')) {
    throw new HttpsErrorV2('invalid-argument', 'Adresse e-mail invalide.');
  }

  const db = getDb();
  const emailHash = crypto.createHash('sha256').update(email).digest('hex');
  const throttleRef = db.collection('emailRateLimits').doc(`reset_${emailHash}`);
  await db.runTransaction(async (t) => {
    const snap = await t.get(throttleRef);
    const lastSent = snap.exists && snap.data()?.lastSentAt?.toMillis
      ? snap.data().lastSentAt.toMillis()
      : 0;
    if (Date.now() - lastSent < 60000) {
      throw new HttpsErrorV2('resource-exhausted', 'Veuillez patienter une minute avant de renvoyer un e-mail de réinitialisation.');
    }
    t.set(throttleRef, {
      lastSentAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  });

  try {
    const resetLink = await admin.auth().generatePasswordResetLink(email);
    const htmlContent = buildNutriZenEmailHtml({
      title: 'Réinitialise ton mot de passe',
      intro: 'Tu as demandé à réinitialiser le mot de passe de ton compte NutriZen. Clique sur le bouton ci-dessous pour en choisir un nouveau.',
      buttonLabel: 'Réinitialiser mon mot de passe',
      buttonUrl: resetLink,
      footerNote: "Si tu n'es pas à l'origine de cette demande, ignore simplement cet e-mail. Ce lien expirera automatiquement.",
    });

    await sendBrevoEmail({
      to: email,
      subject: 'Réinitialisation de ton mot de passe NutriZen',
      htmlContent,
      textContent: `Réinitialise ton mot de passe NutriZen en ouvrant ce lien : ${resetLink}`,
    });

    return { success: true, provider: 'brevo' };
  } catch (err) {
    if (err && err.code === 'auth/user-not-found') {
      return { success: true, provider: 'brevo' };
    }
    console.error(`[sendPasswordResetEmailBrevo] Erreur pour ${email}:`, err);
    if (err instanceof HttpsErrorV2) throw err;
    throw new HttpsErrorV2('internal', "Impossible d'envoyer l'e-mail de réinitialisation.");
  }
});

exports.sendVerificationEmailBrevo = onCallV2({
  cors: true,
  maxInstances: 10,
  secrets: [BREVO_API_KEY],
}, async (request) => {
  if (!request.auth) {
    throw new HttpsErrorV2('unauthenticated', 'Connexion requise.');
  }

  const uid = request.auth.uid;
  const db = getDb();
  const userRef = db.collection('users').doc(uid);
  const userRecord = await admin.auth().getUser(uid);
  if (!userRecord.email) {
    throw new HttpsErrorV2('failed-precondition', 'Aucune adresse e-mail associée à ce compte.');
  }
  if (userRecord.emailVerified) {
    return { success: true, alreadyVerified: true };
  }

  await db.runTransaction(async (t) => {
    const snap = await t.get(userRef);
    const lastSent = snap.exists && snap.data()?.lastVerificationEmailAt?.toMillis
      ? snap.data().lastVerificationEmailAt.toMillis()
      : 0;
    if (Date.now() - lastSent < 45000) {
      throw new HttpsErrorV2('resource-exhausted', 'Veuillez patienter avant de renvoyer un e-mail de vérification.');
    }
    t.set(userRef, {
      lastVerificationEmailAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  });

  try {
    const verifyLink = await admin.auth().generateEmailVerificationLink(userRecord.email);
    const htmlContent = buildNutriZenEmailHtml({
      title: 'Confirme ton adresse e-mail',
      intro: 'Bienvenue sur NutriZen ! Clique sur le bouton ci-dessous pour vérifier ton adresse e-mail.',
      buttonLabel: 'Vérifier mon adresse e-mail',
      buttonUrl: verifyLink,
      footerNote: "Si tu n'as pas créé de compte NutriZen, ignore simplement cet e-mail.",
    });

    await sendBrevoEmail({
      to: userRecord.email,
      subject: 'Vérifie ton adresse e-mail NutriZen',
      htmlContent,
      textContent: `Confirme ton adresse e-mail NutriZen en ouvrant ce lien : ${verifyLink}`,
    });

    return { success: true, provider: 'brevo' };
  } catch (err) {
    console.error(`[sendVerificationEmailBrevo] Erreur pour ${uid}:`, err);
    if (err instanceof HttpsErrorV2) throw err;
    throw new HttpsErrorV2('internal', "Impossible d'envoyer l'e-mail de vérification.");
  }
});

/**
 * Suppression réciproque atomique d'un ami (évite le blocage already_friends au ré-ajout).
 */
exports.removeFriend = functions
  .runWith({ memory: '256MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    await assertAppVersionValid(data?.clientBuildNumber);
    const friendUid = typeof data?.friendUid === 'string' ? data.friendUid.trim() : '';
    if (!friendUid) {
      throw new functions.https.HttpsError('invalid-argument', 'friendUid requis.');
    }

    const db = getDb();
    const uid = context.auth.uid;
    const batch = db.batch();
    batch.delete(db.collection('users').doc(uid).collection('friends').doc(friendUid));
    batch.delete(db.collection('users').doc(friendUid).collection('friends').doc(uid));
    await batch.commit();

    return { success: true };
  });

/**
 * Suppression complète RGPD côté serveur (Admin SDK) :
 * - Libère le pseudo dans usernames/{lower}
 * - Supprime les défis (y compris active/finished), demandes d'amis, liens réciproques,
 *   sous-collections protégées (badges, subscription, usageTracking), public_profiles, social_feed.
 * Exige une ré-authentification récente (<= 5 min via auth_time du token JWT).
 */
exports.deleteUserAccountData = functions
  .runWith({ timeoutSeconds: 120, memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
    }
    const authTime = Number(context.auth.token?.auth_time || 0);
    if (!authTime || (Math.floor(Date.now() / 1000) - authTime) > 300) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'requires-recent-login'
      );
    }

    const db = getDb();
    const uid = context.auth.uid;
    const userRef = db.collection('users').doc(uid);

    // 1. Récupérer le pseudo réservé et la liste d'amis avant suppression
    const [userDoc, friendsSnap] = await Promise.all([
      userRef.get(),
      userRef.collection('friends').get(),
    ]);

    const usernameLower = userDoc.exists ? userDoc.data()?.usernameLower : null;

    // 2. Supprimer les liens d'amitié réciproques chez les amis
    for (const fDoc of friendsSnap.docs) {
      try {
        await db.collection('users').doc(fDoc.id).collection('friends').doc(uid).delete();
      } catch (_) {}
    }

    // 3. Libérer le pseudo réservé si l'utilisateur en est bien propriétaire
    if (usernameLower && typeof usernameLower === 'string') {
      try {
        const unameRef = db.collection('usernames').doc(usernameLower);
        const unameDoc = await unameRef.get();
        if (unameDoc.exists && unameDoc.data()?.uid === uid) {
          await unameRef.delete();
        }
      } catch (_) {}
    }

    // 4. Supprimer les documents globaux (public_profiles, social_feed, challenges, friend_requests)
    const globalDeletes = [
      db.collection('public_profiles').doc(uid).delete().catch(() => {}),
    ];
    const [feedSnap, c1, c2, fr1, fr2] = await Promise.all([
      db.collection('social_feed').where('userId', '==', uid).get(),
      db.collection('challenges').where('creatorUid', '==', uid).get(),
      db.collection('challenges').where('opponentUid', '==', uid).get(),
      db.collection('friend_requests').where('fromUid', '==', uid).get(),
      db.collection('friend_requests').where('toUid', '==', uid).get(),
    ]);
    for (const snap of [feedSnap, c1, c2, fr1, fr2]) {
      for (const doc of snap.docs) {
        globalDeletes.push(doc.ref.delete().catch(() => {}));
      }
    }
    await Promise.all(globalDeletes);

    // 5. Supprimer récursivement users/{uid} et toutes ses sous-collections
    if (typeof db.recursiveDelete === 'function') {
      await db.recursiveDelete(userRef);
    } else {
      const subcols = await userRef.listCollections();
      for (const col of subcols) {
        const docs = await col.listDocuments();
        for (const d of docs) await d.delete().catch(() => {});
      }
      await userRef.delete().catch(() => {});
    }

    return { success: true };
  });
