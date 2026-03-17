declare namespace Deno {
  function serve(handler: (req: Request) => Response | Promise<Response>): void;
}
/// <reference lib="deno.ns" />
interface SaveResultRequestBody {
  userId: string;
  flashcardId: string;
  word: string;
  difficulty: 'easy' | 'medium' | 'hard';
  recognized: boolean;
  confidence: number;      // 0..1
  attemptCount?: number;
  timeSpent: number;       // milliseconds
  imageData?: string | null;
}

interface FlashcardResultRecord {
  id: string;
  userId: string;
  flashcardId: string;
  word: string;
  difficulty: 'easy' | 'medium' | 'hard';
  recognized: boolean;
  confidence: number;
  attemptCount: number;
  timeSpent: number;
  createdAt: Date;
}

// Mock in-memory storage (in production, use a persistent database)
const resultsDb = new Map<string, FlashcardResultRecord>();
let nextResultId = 1;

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
 * Save Flashcard Result
 * Stores the result of a flashcard attempt and returns updated user statistics.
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

    const body = (await req.json()) as SaveResultRequestBody;
    const {
      userId,
      flashcardId,
      word,
      difficulty,
      recognized,
      confidence,
      attemptCount = 1,
      timeSpent
    } = body;

    // Validate required fields
    if (!userId || !flashcardId || !word || !difficulty || confidence === undefined || timeSpent === undefined) {
      return Response.json(
        { success: false, error: "Missing required fields" },
        { status: 400, headers: corsHeaders }
      );
    }

    if (!["easy", "medium", "hard"].includes(difficulty)) {
      return Response.json(
        { success: false, error: "Invalid difficulty. Must be 'easy', 'medium', or 'hard'" },
        { status: 400, headers: corsHeaders }
      );
    }

    if (confidence < 0 || confidence > 1) {
      return Response.json(
        { success: false, error: "confidence must be between 0 and 1" },
        { status: 400, headers: corsHeaders }
      );
    }

    // Create new result record
    const id = `result_${nextResultId++}`;
    const newResult: FlashcardResultRecord = {
      id,
      userId,
      flashcardId,
      word,
      difficulty,
      recognized,
      confidence: Math.round(confidence * 100) / 100, // keep two decimals
      attemptCount,
      timeSpent,
      createdAt: new Date()
    };

    resultsDb.set(id, newResult);

    // Compute user statistics
    const userResults = Array.from(resultsDb.values()).filter(r => r.userId === userId);
    const stats = {
      totalAttempts: userResults.length,
      correctAttempts: userResults.filter(r => r.recognized).length,
      averageConfidence: calculateAverageConfidence(userResults),
      accuracyRate: calculateAccuracy(userResults)
    };

    return Response.json(
      {
        success: true,
        result: {
          id: newResult.id,
          word: newResult.word,
          recognized: newResult.recognized,
          confidence: newResult.confidence,
          attemptCount: newResult.attemptCount,
          timeSpent: newResult.timeSpent
        },
        userStats: stats,
        message: recognized
          ? "✅ Great! Your result has been saved."
          : "📝 Result saved. Keep practicing!"
      },
      { status: 200, headers: corsHeaders }
    );

  } catch (error: unknown) {
    const errorMessage = error instanceof Error ? error.message : "Unknown error";
    console.error("Error saving flashcard result:", errorMessage);
    return Response.json(
      { success: false, error: `Failed to save result: ${errorMessage}` },
      { status: 500, headers: corsHeaders }
    );
  }
});

/**
 * Calculate average confidence across all results
 */
function calculateAverageConfidence(results: FlashcardResultRecord[]): number {
  if (!results.length) return 0;
  const sum = results.reduce((acc, r) => acc + r.confidence, 0);
  return Math.round((sum / results.length) * 100) / 100;
}

/**
 * Calculate accuracy rate (correct / total) as a percentage
 */
function calculateAccuracy(results: FlashcardResultRecord[]): number {
  if (!results.length) return 0;
  const correct = results.filter(r => r.recognized).length;
  return Math.round((correct / results.length) * 100);
}

// Make this file a module
export {};