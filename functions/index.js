const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');

admin.initializeApp();
const getDb = () => admin.firestore();

async function assertAppVersionValid(clientBuildNumber) {
  const db = getDb();
  const configDoc = await db.collection('config').doc('app_version').get();
  if (configDoc.exists) {
    const config = configDoc.data() || {};
    const minRequired = Number(config.minRequiredBuildNumber || 1);
    const isMaintenance = config.isMaintenance === true;
    const clientVersion = Number(clientBuildNumber || 0);

    if (isMaintenance) {
      throw new functions.https.HttpsError('unavailable', 'SERVEUR_EN_MAINTENANCE');
    }
    if (clientVersion < minRequired) {
      throw new functions.https.HttpsError('failed-precondition', 'VERSION_OBSOLETE');
    }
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
 */
exports.callAI = functions
  .runWith({ timeoutSeconds: 120, memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.app) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Requête rejetée : Play Integrity / App Check token invalide ou absent.'
      );
    }

    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'L\'utilisateur doit être authentifié.');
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

exports.updateUserStreak = functions.https.onCall(async (data, context) => {
  if (!context.app) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Requête rejetée : Play Integrity / App Check token invalide ou absent.'
    );
  }
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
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

exports.evaluateAndAwardBadges = functions.https.onCall(async (data, context) => {
  if (!context.app) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Requête rejetée : Play Integrity / App Check token invalide ou absent.'
    );
  }
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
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
    scansCount,
    ecoScansSnap,
    nutriAScansSnap,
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
    userRef.collection('scannedProducts').count().get(),
    userRef.collection('scannedProducts').where('ecoScore', 'in', ['A', 'B']).get(),
    userRef.collection('scannedProducts').where('nutriScore', '==', 'A').get(),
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
  const scanTotal = scansCount.data().count;
  const ecoScansCount = ecoScansSnap.size;
  const nutriACount = nutriAScansSnap.size;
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
  if (serverMacroMaster || (data && data.macroMasterAchieved === true)) {
    badgeStates.push({ id: 'macro_master', progress: 1, unlocked: true });
  }
  if (data && data.socialCheerSent === true) {
    badgeStates.push({ id: 'social_cheer', progress: 1, unlocked: true });
  }
  if (data && data.socialPodiumAchieved === true) {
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
 * Recherche sécurisée d'un utilisateur par e-mail ou UID pour ajout d'ami (Point 63 & 65)
 */
exports.findUserByEmailOrUid = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const query = typeof data?.query === 'string' ? data.query.trim() : '';
  if (!query || query.length > 150) {
    throw new functions.https.HttpsError('invalid-argument', 'Requête invalide.');
  }

  const db = getDb();
  let targetUid = null;

  if (query.includes('@')) {
    try {
      const userRecord = await admin.auth().getUserByEmail(query.toLowerCase());
      targetUid = userRecord.uid;
    } catch (_) {
      return { found: false };
    }
  } else {
    // 1. Recherche par pseudo (insensible à la casse) dans public_profiles
    const lowerQuery = query.toLowerCase();
    const pubLowerSnap = await db.collection('public_profiles')
      .where('displayNameLower', '==', lowerQuery)
      .limit(1)
      .get();
    if (!pubLowerSnap.empty) {
      targetUid = pubLowerSnap.docs[0].id;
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
      const userNameSnap = await db.collection('users')
        .where('displayName', '==', query)
        .limit(1)
        .get();
      if (!userNameSnap.empty) {
        targetUid = userNameSnap.docs[0].id;
      }
    }
    // 4. Fallback UID direct
    if (!targetUid) {
      targetUid = query;
    }
  }

  if (!targetUid || targetUid === context.auth.uid) {
    return { found: false };
  }

  // Vérifier blocage dans les deux sens (Point 6)
  const [blockedByMe, blockedMe, pubDoc, userDoc] = await Promise.all([
    db.collection('users').doc(context.auth.uid).collection('blocked').doc(targetUid).get(),
    db.collection('users').doc(targetUid).collection('blocked').doc(context.auth.uid).get(),
    db.collection('public_profiles').doc(targetUid).get(),
    db.collection('users').doc(targetUid).get(),
  ]);

  if (blockedByMe.exists || blockedMe.exists || (!pubDoc.exists && !userDoc.exists)) {
    return { found: false };
  }

  const displayName = (pubDoc.exists && pubDoc.data().displayName) ||
    (userDoc.exists && (userDoc.data().displayName || userDoc.data().firstName)) ||
    'Ami NutriZen';

  return {
    found: true,
    uid: targetUid,
    displayName: String(displayName),
  };
});

/**
 * Calcul sécurisé côté serveur du score et de la clôture d'un duel (Points 4, 5, 68, 69)
 */
exports.evaluateDuel = functions.https.onCall(async (data, context) => {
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
    if (c.type === 'steps' || c.type === 'calories') {
      const snap = await db.collection('users').doc(uid).collection('activities')
        .where('timestamp', '>=', startTs)
        .where('timestamp', '<=', endTs)
        .get();
      let total = 0;
      for (const doc of snap.docs) {
        const d = doc.data();
        if (c.type === 'steps') {
          if (d.activityType === 'Marche_Auto') {
            if (typeof d.steps === 'number' && d.steps > 0) {
              total += d.steps;
            } else {
              const desc = String(d.description || '').replace(/[\s,.]/g, '');
              const match = /(\d+)(?:pas|steps?|歩|걸음)?/i.exec(desc);
              if (match) total += parseFloat(match[1]) || 0;
            }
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
exports.toggleFeedLike = functions.https.onCall(async (data, context) => {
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
 * Envoi réel d'un encouragement via FCM Push (Point 66)
 */
exports.sendEncouragementPush = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentification requise.');
  }
  await assertAppVersionValid(data?.clientBuildNumber);
  const friendUid = data?.friendUid;
  if (!friendUid || typeof friendUid !== 'string') {
    throw new functions.https.HttpsError('invalid-argument', 'friendUid requis.');
  }

  const db = getDb();
  const [senderDoc, targetDoc, blockedDoc] = await Promise.all([
    db.collection('users').doc(context.auth.uid).get(),
    db.collection('users').doc(friendUid).get(),
    db.collection('users').doc(friendUid).collection('blocked').doc(context.auth.uid).get()
  ]);

  if (blockedDoc.exists || !targetDoc.exists) {
    return { sent: false };
  }

  const senderName = (senderDoc.exists && (senderDoc.data().displayName || senderDoc.data().firstName)) || 'Un ami';
  const fcmToken = targetDoc.data().fcmToken;
  if (!fcmToken) return { sent: false };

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
    return { sent: true };
  } catch (err) {
    console.error('Erreur sendEncouragementPush:', err);
    return { sent: false };
  }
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
  const authHeader = (req.headers['authorization'] || '').replace(/^Bearer\s+/i, '');
  const expectedSecret = process.env.REVENUECAT_WEBHOOK_SECRET;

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
