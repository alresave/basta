import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const RATE_WINDOW_MS = 10_000;
const MAX_REQUESTS_PER_WINDOW = 20;
const userWindows = new Map<string, number[]>();

function normalizeSpanish(value: string): string {
  return value
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/\s+/g, ' ');
}

function isRateLimited(userId: string): boolean {
  const now = Date.now();
  const timestamps = (userWindows.get(userId) ?? []).filter(
    (ts) => now - ts < RATE_WINDOW_MS,
  );
  if (timestamps.length >= MAX_REQUESTS_PER_WINDOW) {
    userWindows.set(userId, timestamps);
    return true;
  }
  timestamps.push(now);
  userWindows.set(userId, timestamps);
  return false;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') {
    return Response.json({ error: 'Method not allowed' }, { status: 405 });
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  if (!supabaseUrl || !supabaseAnonKey) {
    return Response.json(
      { error: 'Supabase environment not configured' },
      { status: 500 },
    );
  }

  const client = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: authData, error: authError } = await client.auth.getUser();
  if (authError || !authData.user) {
    return Response.json({ error: 'Unauthorized' }, { status: 401 });
  }

  if (isRateLimited(authData.user.id)) {
    return Response.json({ error: 'Too many requests' }, { status: 429 });
  }

  const body = await req.json().catch(() => null);
  const rawWord = typeof body?.word === 'string' ? body.word : '';
  const rawLetter = typeof body?.letter === 'string' ? body.letter : '';
  const normalizedWord = normalizeSpanish(rawWord);

  if (normalizedWord.length < 1 || normalizedWord.length > 48) {
    return Response.json({
      valid: false,
      reason: 'invalid_length',
    });
  }

  if (rawLetter.trim().length > 0) {
    const normalizedLetter = normalizeSpanish(rawLetter);
    if (!normalizedWord.startsWith(normalizedLetter)) {
      return Response.json({
        valid: false,
        reason: 'letter_mismatch',
      });
    }
  }

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 3000);
    const res = await fetch(
      `https://api.dictionaryapi.dev/api/v2/entries/es/${encodeURIComponent(normalizedWord)}`,
      { signal: controller.signal },
    );
    clearTimeout(timeout);
    if (!res.ok) {
      return Response.json({ valid: false, reason: 'not_found' });
    }
    const decoded = await res.json();
    const definition =
      Array.isArray(decoded) &&
      decoded[0]?.meanings?.[0]?.definitions?.[0]?.definition;
    if (typeof definition === 'string' && definition.trim().length > 0) {
      return Response.json({
        valid: true,
        definition: definition.trim(),
        source: 'edge-dictionary',
      });
    }
    return Response.json({ valid: false, reason: 'not_found' });
  } catch {
    return Response.json({ valid: false, reason: 'lookup_failed' });
  }
});
