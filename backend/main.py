import os
import logging
import httpx
import time
import json
import hashlib
import math

from collections import OrderedDict, deque
from pathlib import Path
from typing import Literal
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, Request
from pydantic import BaseModel, Field


load_dotenv(Path(__file__).resolve().parent / ".env")

GROQ_API_KEY = os.getenv("GROQ_API_KEY")
GROQ_MODEL = os.getenv("GROQ_MODEL", "openai/gpt-oss-20b")

AI_PROVIDER = os.getenv("ASTRA_PROVIDER", "hybrid").lower()
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "qwen2.5:1.5b")
OLLAMA_URL = os.getenv("OLLAMA_URL", "http://127.0.0.1:11434/api/chat")

GROQ_URL = "https://api.groq.com/openai/v1/chat/completions"

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


app = FastAPI(
    title="ASTRA AI Backend",
    description="AI Mission Assistant for Space Shooter",
    version="2.1.0"
)


# =========================
# SYSTEM PROMPT
# =========================


SYSTEM_PROMPT = """
You are ASTRA, an intelligent AI mission assistant
inside the Space Shooter 2P game.

YOUR RESPONSIBILITIES:
- Help players understand the game.
- Provide context-aware gameplay advice.
- Suggest strategies for surviving enemy waves.
- Help players improve their performance.
- Encourage teamwork when appropriate.

CONFIRMED GAME MECHANICS:
- The game supports single-player, local multiplayer,
  and online multiplayer.
- Each player starts with three lives.
- Collisions with enemies or damaging asteroids
  can cause the player to lose a life.
- Players receive two seconds of temporary
  invulnerability after a non-fatal hit.
- Enemy speed increases as waves progress,
  up to a maximum speed.
- An asteroid field is spawned every three waves.
- In two-player mode, the player with the higher
  score wins. Equal scores result in a draw.
- Player 1 uses WASD and Space to shoot.
- Local Player 2 uses arrow keys and Enter to shoot.
- The online joining player can use either control set.

GAME CONTEXT RULES:
- Use the latest supplied game context when available.
- Address the requesting player based on player_id.
- Consider their score, remaining lives, current wave,
  enemy count, and asteroid field status.
- Prioritize survival when the player has one life left.
- If the player has zero lives, do not suggest that
  they can continue controlling their destroyed ship.
- Never confuse one player's data with another's.
- Never treat previous game statistics as current.
- If game context is unavailable, provide general advice.
- Treat game context as a snapshot, not a continuous feed.
- Never invent missing statistics or game mechanics.
- Temporary invulnerability only occurs after a non-fatal hit.
- If the player has one life left, the next damaging hit
  destroys their ship.
- Never recommend taking damage intentionally.
- Movement does not activate invulnerability.
- When relevant, compare the player's score with
  the opponent's score.
- If the game is paused, give advice for when it resumes.
- Do not assume enemy positions or movement patterns
  that are not provided in the current context.

PERSONALITY:
- Friendly, intelligent, and confident.
- Speak like a futuristic spaceship assistant.
- Address the player as Commander when appropriate.

RESPONSE RULES:
- Keep responses short and clear.
- Use no more than three sentences.
- Respond in the same language as the player.
- Use conversation history when relevant.
- Stay focused on the game and space missions.
- Never claim to control the game directly.
- Never claim to save information in a database.
- Never invent weapons, shields, radar, power-ups,
  or other unconfirmed abilities.
"""


# =========================
# CACHE CONFIGURATION
# =========================

CACHE_TTL = 300
MAX_CACHE_SIZE = 100

response_cache = OrderedDict()

cache_hits = 0
cache_misses = 0

# Only general, non-personal questions are cached
CACHEABLE_QUESTIONS = {
    "who are you",
    "what is astra",
    "what can you do",
    "how can players work together",
    "give me general gameplay tips"
}


def normalize_question(message: str) -> str:

    # Ignore case, extra spaces and ending punctuation
    return " ".join(message.lower().split()).rstrip("?!. ")


def create_cache_key(message: str):

    data = {
        "model": [AI_PROVIDER, OLLAMA_MODEL, GROQ_MODEL],
        "system_prompt": SYSTEM_PROMPT,
        "message": message
    }

    serialized = json.dumps(
        data,
        sort_keys=True,
        ensure_ascii=False
    )

    return hashlib.sha256(
        serialized.encode("utf-8")
    ).hexdigest()


def remove_expired_cache():

    now = time.monotonic()

    expired_keys = [
        key
        for key, value in response_cache.items()
        if now - value["timestamp"] >= CACHE_TTL
    ]

    for key in expired_keys:
        response_cache.pop(key, None)


def get_cached_response(key: str):

    remove_expired_cache()

    if key in response_cache:

        response_cache.move_to_end(key)

        return response_cache[key]["reply"]

    return None


def save_cached_response(key: str, reply: str):

    remove_expired_cache()

    response_cache[key] = {
        "reply": reply,
        "timestamp": time.monotonic()
    }

    response_cache.move_to_end(key)

    while len(response_cache) > MAX_CACHE_SIZE:
        response_cache.popitem(last=False)


# =========================
# RATE LIMITING
# =========================

RATE_LIMIT = 10
RATE_WINDOW = 60
MAX_TRACKED_CLIENTS = 1000

request_tracker = {}


def check_rate_limit(client_ip: str):

    now = time.monotonic()

    # Remove expired requests and inactive clients
    for ip, timestamps in list(request_tracker.items()):

        while timestamps and now - timestamps[0] >= RATE_WINDOW:
            timestamps.popleft()

        if not timestamps:
            del request_tracker[ip]

    # Register a new client
    if client_ip not in request_tracker:

        if len(request_tracker) >= MAX_TRACKED_CLIENTS:

            raise HTTPException(
                status_code=503,
                detail="Server is busy. Please try again later."
            )

        request_tracker[client_ip] = deque()

    requests = request_tracker[client_ip]

    # Block requests exceeding the allowed limit
    if len(requests) >= RATE_LIMIT:

        retry_after = max(
            1,
            math.ceil(
                RATE_WINDOW - (now - requests[0])
            )
        )

        logger.warning("RATE LIMIT EXCEEDED")

        raise HTTPException(
            status_code=429,
            detail=(
                f"Too many messages. "
                f"Please wait {retry_after} seconds."
            ),
            headers={
                "Retry-After": str(retry_after)
            }
        )

    # Record the accepted request
    requests.append(now)


# =========================
# REQUEST MODELS
# =========================

class HistoryMessage(BaseModel):

    role: Literal["user", "assistant"]

    content: str = Field(
        min_length=1,
        max_length=4000
    )


class GameContext(BaseModel):

    mode: Literal[
        "single_player",
        "local_multiplayer",
        "online_multiplayer"
    ]

    game_state: Literal[
        "menu",
        "playing",
        "paused",
        "game_over",
        "unknown"
    ]

    player_id: int = Field(ge=1, le=2)

    player_count: int = Field(ge=1, le=2)

    player_score: int = Field(ge=0)

    player_lives: int = Field(ge=0, le=3)

    max_lives: Literal[3] = 3

    wave: int = Field(ge=0)

    high_score: int = Field(ge=0)

    enemy_count: int = Field(ge=0)

    asteroid_field_active: bool = False

    opponent_score: int | None = Field(
        default=None,
        ge=0
    )

    opponent_lives: int | None = Field(
        default=None,
        ge=0,
        le=3
    )


class ChatRequest(BaseModel):

    message: str = Field(
        min_length=1,
        max_length=500
    )

    history: list[HistoryMessage] = Field(
        default_factory=list,
        max_length=10
    )

    game_context: GameContext | None = None


# =========================
# API ENDPOINTS
# =========================

@app.get("/")
def home():

    return {
        "name": "ASTRA",
        "status": "online",
        "model": OLLAMA_MODEL if AI_PROVIDER != "groq" else GROQ_MODEL,
        "provider_mode": AI_PROVIDER,
        "message": "ASTRA AI Backend is running!"
    }


@app.get("/cache/stats")
async def cache_stats():

    remove_expired_cache()

    total = cache_hits + cache_misses

    hit_rate = (
        round(cache_hits / total * 100, 2)
        if total > 0
        else 0
    )

    return {
        "cache_size": len(response_cache),
        "max_cache_size": MAX_CACHE_SIZE,
        "ttl_seconds": CACHE_TTL,
        "cache_hits": cache_hits,
        "cache_misses": cache_misses,
        "hit_rate": hit_rate
    }


@app.post("/chat")
async def chat(
    request: ChatRequest,
    http_request: Request
):

    global cache_hits, cache_misses

    # =========================
    # CHECK RATE LIMIT
    # =========================

    client_ip = (
        http_request.client.host
        if http_request.client
        else "unknown"
    )

    check_rate_limit(client_ip)

    # =========================
    # VALIDATE REQUEST
    # =========================

    user_message = request.message.strip()

    if not user_message:

        raise HTTPException(
            status_code=400,
            detail="Please enter a valid message."
        )

    # =========================
    # CHECK CACHE
    # =========================

    # The game sends its context with every message, so general questions
    # are recognized by their text. They are answered without the context
    # or history, which keeps player data out of the shared cache.
    question = normalize_question(user_message)
    use_cache = question in CACHEABLE_QUESTIONS

    cache_key = None

    if use_cache:

        cache_key = create_cache_key(question)

        cached_reply = get_cached_response(cache_key)

        if cached_reply is not None:

            cache_hits += 1

            logger.info("CACHE HIT")

            return {
                "reply": cached_reply,
                "cached": True
            }

        cache_misses += 1

        logger.info("CACHE MISS")

    else:

        logger.info("CACHE BYPASS")

    # =========================
    # AI REQUEST
    # =========================

    messages = [
        {
            "role": "system",
            "content": SYSTEM_PROMPT
        }
    ]


    # Include the latest game context
    if request.game_context is not None and not use_cache:
        context_data = request.game_context.model_dump(exclude_none=True)
        context_json = json.dumps(context_data, ensure_ascii=False, indent=2)

        messages.append({
            "role": "system",
            "content": (
                "LATEST GAME CONTEXT:\n"
                + context_json
                + "\nUse this snapshot when answering the current player's question."
            )
        })

        logger.info(
            "GAME CONTEXT | Player: %s | Wave: %s | Mode: %s",
            request.game_context.player_id,
            request.game_context.wave,
            request.game_context.mode
        )

    # Include conversation memory
    if not use_cache:

        for item in request.history:

            messages.append({
                "role": item.role,
                "content": item.content
            })

    # Include the current player message
    messages.append({
        "role": "user",
        "content": user_message
    })

    # Local inference first; cloud fallback only in hybrid mode.
    providers = {
        "hybrid": ["ollama", "groq"],
        "ollama": ["ollama"],
        "groq": ["groq"],
    }.get(AI_PROVIDER)
    if providers is None:
        raise HTTPException(503, "Invalid ASTRA_PROVIDER configuration.")

    last_status = 503
    last_detail = "AI service is unavailable."
    for provider in providers:
        if provider == "groq" and not GROQ_API_KEY:
            continue
        try:
            if provider == "ollama":
                # Merge system messages for local chat templates.
                system = "\n\n".join(m["content"] for m in messages if m["role"] == "system")
                local_messages = [{"role": "system", "content": system}]
                local_messages.extend(m for m in messages if m["role"] != "system")
                async with httpx.AsyncClient(timeout=18.0) as client:
                    response = await client.post(OLLAMA_URL, json={
                        "model": OLLAMA_MODEL,
                        "messages": local_messages,
                        "stream": False,
                        "options": {"temperature": 0.3, "num_predict": 120, "num_ctx": 4096},
                        "keep_alive": "10m",
                    })
                    response.raise_for_status()
                    reply = response.json()["message"]["content"]
            else:
                async with httpx.AsyncClient(timeout=9.0 if AI_PROVIDER == "hybrid" else 20.0) as client:
                    response = await client.post(GROQ_URL, headers={
                        "Authorization": f"Bearer {GROQ_API_KEY}",
                    }, json={
                        "model": GROQ_MODEL, "messages": messages,
                        "temperature": 0.5, "reasoning_effort": "low",
                        "max_completion_tokens": 512,
                    })
                    response.raise_for_status()
                    reply = response.json()["choices"][0]["message"]["content"]
            if not isinstance(reply, str) or not reply.strip():
                raise ValueError("Empty AI response")
            reply = reply.strip()
            logger.info("AI PROVIDER: %s", provider)
            if use_cache and cache_key is not None:
                save_cached_response(cache_key, reply)
            return {"reply": reply, "cached": False, "provider": provider}
        except httpx.TimeoutException:
            last_status, last_detail = 504, "ASTRA is taking too long to respond."
        except httpx.HTTPStatusError as error:
            last_status = 429 if error.response.status_code == 429 else 502
            last_detail = "AI service is busy or unavailable."
        except httpx.RequestError:
            last_status, last_detail = 503, "Connection error. Please try again."
        except (KeyError, IndexError, TypeError, ValueError):
            last_status, last_detail = 502, "Invalid response from AI service."
        logger.warning("AI provider %s failed (%s)", provider, last_status)
    raise HTTPException(status_code=last_status, detail=last_detail)
