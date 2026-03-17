declare namespace Deno {
  function serve(handler: (req: Request) => Response | Promise<Response>): void;
}
/// <reference lib="deno.ns" />
// Mock database for demo purposes (replace with actual database calls in production)
interface DbFlashcard {
  id: string;
  word: string;
  difficulty: 'easy' | 'medium' | 'hard';
  description?: string;
  imageUrl?: string;
}

interface FlashcardResult {
  flashcardId: string;
  recognized: boolean;
}

interface RequestBody {
  difficulty: string;
  count?: number;
  userId: string;
}

// Sample flashcard data
const mockFlashcards: DbFlashcard[] = [
  { id: "1", word: "HELLO", difficulty: "easy", description: "A greeting" },
  { id: "2", word: "THANK", difficulty: "easy", description: "Expression of gratitude" },
  { id: "3", word: "HAPPY", difficulty: "easy", description: "Feeling joy" },
  { id: "4", word: "GOODBYE", difficulty: "easy", description: "Farewell" },
  { id: "5", word: "PLEASE", difficulty: "easy", description: "Polite request" },
  { id: "6", word: "FRIEND", difficulty: "medium", description: "A close person" },
  { id: "7", word: "UNDERSTAND", difficulty: "medium", description: "Comprehend" },
  { id: "8", word: "BEAUTIFUL", difficulty: "medium", description: "Aesthetically pleasing" },
  { id: "9", word: "IMPORTANT", difficulty: "medium", description: "Of great significance" },
  { id: "10", word: "CELEBRATE", difficulty: "medium", description: "Commemorate joyfully" },
  { id: "11", word: "ACCOMPLISHMENT", difficulty: "hard", description: "Achievement" },
  { id: "12", word: "COMMUNICATION", difficulty: "hard", description: "Exchange of information" },
  { id: "13", word: "RESPONSIBLE", difficulty: "hard", description: "Accountable" },
  { id: "14", word: "INDEPENDENCE", difficulty: "hard", description: "Self-reliance" },
  { id: "15", word: "PERSEVERANCE", difficulty: "hard", description: "Persistence" }
];

// Mock storage for results (in production this would be a database)
const mockResults: FlashcardResult[] = [];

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
  // In production, verify with Firebase Admin SDK
  // Basic validation for demo: check JWT format (header.payload.signature)
  const parts = token.split('.');
  if (parts.length !== 3 || token.length < 20) {
    return { valid: false, error: 'Invalid token format' };
  }
  return { valid: true }; // userId would be extracted from payload in production
}

/**
 * Get Random Flashcards
 * Fetches random flashcards by difficulty level, prioritising unlearned cards.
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

    const body = (await req.json()) as RequestBody;
    const { difficulty, count = 5, userId } = body;

    if (!difficulty || !userId) {
      return Response.json(
        { success: false, error: "Missing required fields: difficulty, userId" },
        { status: 400, headers: corsHeaders }
      );
    }

    // Validate difficulty
    if (!["easy", "medium", "hard"].includes(difficulty)) {
      return Response.json(
        { success: false, error: "Invalid difficulty. Must be 'easy', 'medium', or 'hard'" },
        { status: 400, headers: corsHeaders }
      );
    }

    // Filter by difficulty
    const flashcards = mockFlashcards.filter((f) => f.difficulty === difficulty);

    if (flashcards.length === 0) {
      return Response.json(
        {
          success: true,
          flashcards: [],
          count: 0,
          difficulty,
          message: `No flashcards found for difficulty: ${difficulty}`
        },
        { status: 200, headers: corsHeaders }
      );
    }

    // Shuffle and select requested number
    const shuffled = [...flashcards].sort(() => Math.random() - 0.5);
    const selected = shuffled.slice(0, Math.min(count, flashcards.length));

    // Get IDs of cards the user has already recognized
    const learnedIds = new Set(
      mockResults
        .filter((r) => r.recognized)
        .map((r) => r.flashcardId)
    );

    // Prioritise unlearned cards
    const unlearned = selected.filter((f) => !learnedIds.has(f.id));
    const finalCards = unlearned.length > 0 ? unlearned : selected;

    return Response.json(
      {
        success: true,
        flashcards: finalCards.map((f) => ({
          id: f.id,
          word: f.word,
          difficulty: f.difficulty,
          description: f.description ?? null,
          imageUrl: f.imageUrl ?? null
        })),
        count: finalCards.length,
        difficulty
      },
      { status: 200, headers: corsHeaders }
    );
  } catch (error: unknown) {
    const errorMessage = error instanceof Error ? error.message : "Unknown error";
    console.error("Error fetching flashcards:", errorMessage);
    return Response.json(
      { success: false, error: `Failed to fetch flashcards: ${errorMessage}` },
      { status: 500, headers: corsHeaders }
    );
  }
});

// Make this file a module to avoid global variable conflicts
export {};