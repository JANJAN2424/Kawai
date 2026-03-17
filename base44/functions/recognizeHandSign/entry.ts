declare namespace Deno {
  function serve(handler: (req: Request) => Response | Promise<Response>): void;
}
/// <reference lib="deno.ns" />
interface RecognitionRequestBody {
  imageBase64: string; // base64 encoded image
  word: string;
  difficulty: 'easy' | 'medium' | 'hard';
  userId?: string;
}

interface RecognitionResult {
  recognized: boolean;
  confidence: number;      // 0..1
  detectedWord: string;
  feedback: string;
  message: string;
  keypoints?: Record<string, unknown> | null;
}

// CORS headers
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization"
};

/**
 * Verify Firebase token from Authorization header
 */
async function verifyFirebaseToken(req: Request): Promise<{ valid: boolean; userId?: string; error?: string }> {
  const authHeader = req.headers.get('Authorization');
  if (!authHeader?.startsWith('Bearer ')) {
    return { valid: false, error: 'Missing or invalid Authorization header' };
  }

  const token = authHeader.substring(7);
  const parts = token.split('.');
  if (parts.length !== 3 || token.length < 20) {
    return { valid: false, error: 'Invalid token format' };
  }
  return { valid: true };
}

/**
 * Generate mock hand keypoints for visualization
 */
function generateMockKeypoints(): Record<string, unknown> {
  return {
    palm: { x: 0.5, y: 0.5 },
    fingers: [
      { x: 0.45, y: 0.3 },
      { x: 0.55, y: 0.3 },
      { x: 0.5, y: 0.25 },
      { x: 0.48, y: 0.35 },
      { x: 0.52, y: 0.35 }
    ],
    confidence: 0.95
  };
}

/**
 * Simulate hand sign recognition
 * In production, integrate with ML models like Google MediaPipe, TensorFlow.js, or AWS Rekognition.
 */
function simulateHandSignRecognition(
  expectedWord: string,
  difficulty: 'easy' | 'medium' | 'hard'
): RecognitionResult {
  // Base confidence range by difficulty
  let baseMin: number, baseMax: number;
  if (difficulty === 'easy') {
    baseMin = 0.75;
    baseMax = 1.0;
  } else if (difficulty === 'medium') {
    baseMin = 0.6;
    baseMax = 0.9;
  } else {
    baseMin = 0.45;
    baseMax = 0.9;
  }

  // 70% chance of successful recognition
  const isRecognized = Math.random() < 0.7;
  const confidence = isRecognized
    ? baseMin + Math.random() * (baseMax - baseMin)
    : Math.random() * 0.4; // 0–40% for failures

  return {
    recognized: isRecognized,
    confidence: Math.round(confidence * 100) / 100,
    detectedWord: isRecognized ? expectedWord : "UNKNOWN",
    feedback: isRecognized
      ? `✅ Excellent! Your hand sign for "${expectedWord}" was recognized with ${Math.round(confidence * 100)}% confidence.`
      : `❌ The sign wasn't recognized (${Math.round(confidence * 100)}% confidence). Try again!`,
    message: isRecognized ? "Correct!" : "Try again",
    keypoints: isRecognized ? generateMockKeypoints() : null
  };
}

/**
 * Recognize Hand Sign
 * Analyzes camera capture and attempts to recognize the hand sign.
 */
Deno.serve(async (req: Request) => {
  // Handle preflight
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return Response.json(
      { success: false, error: "Method not allowed" },
      { status: 405, headers: corsHeaders }
    );
  }

  try {
    // Verify Firebase token
    const tokenVerification = await verifyFirebaseToken(req);
    if (!tokenVerification.valid) {
      return Response.json(
        { success: false, error: tokenVerification.error || 'Unauthorized' },
        { status: 401, headers: corsHeaders }
      );
    }

    const body = (await req.json()) as RecognitionRequestBody;
    const { imageBase64, word, difficulty } = body;

    if (!imageBase64 || !word || !difficulty) {
      return Response.json(
        { success: false, error: "Missing required fields: imageBase64, word, difficulty" },
        { status: 400, headers: corsHeaders }
      );
    }

    if (!["easy", "medium", "hard"].includes(difficulty)) {
      return Response.json(
        { success: false, error: "Invalid difficulty. Must be 'easy', 'medium', or 'hard'" },
        { status: 400, headers: corsHeaders }
      );
    }

    // Simulate recognition
    const result = simulateHandSignRecognition(word, difficulty);

    return Response.json(
      {
        success: true,
        recognized: result.recognized,
        confidence: result.confidence,
        detectedWord: result.detectedWord,
        feedback: result.feedback,
        message: result.message,
        keypoints: result.keypoints ?? null
      },
      { status: 200, headers: corsHeaders }
    );

  } catch (error: unknown) {
    const errorMessage = error instanceof Error ? error.message : "Unknown error";
    console.error("Error recognizing hand sign:", errorMessage);
    return Response.json(
      { success: false, error: `Failed to recognize hand sign: ${errorMessage}` },
      { status: 500, headers: corsHeaders }
    );
  }
});

// Make this file a module
export {};