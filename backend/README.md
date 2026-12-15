# ASTRA – AI Mission Assistant

## Overview

ASTRA is an intelligent, context-aware AI mission assistant integrated into the Space Shooter 2P game. It provides players with personalized gameplay assistance, tactical recommendations, and real-time mission information.

## Features

- Context-aware AI responses based on the current game state.
- Real-time player scores, lives, waves, and enemy information.
- Single-player support.
- Local multiplayer support.
- Online multiplayer support.
- Independent conversation history for each player.
- Automatic player identification in online matches.
- Conversation reset when starting a new match.
- Local gameplay input suppression while using the assistant.
- Response caching, rate limiting, and error handling.

## Technologies

- Godot Engine
- GDScript
- Python
- FastAPI
- Groq API
- GPT-OSS-20B
- REST API
- JSON

## Backend Setup

From the project root, navigate to the backend directory:

```powershell
cd backend
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

Create the environment configuration file:

```powershell
Copy-Item .env.example .env
```

Configure your Groq API key in the `.env` file.

Start the backend server:

```powershell
uvicorn main:app --host 0.0.0.0 --port 8000
```

The backend is available at:

- API: http://127.0.0.1:8000
- API Documentation: http://127.0.0.1:8000/docs

## Using ASTRA

In single-player and local multiplayer modes, open the pause menu and select AI Copilot.

In online multiplayer mode, select the AI Copilot button during gameplay. Each player can interact with ASTRA independently without pausing the entire match.

## Online Configuration

The default backend address is localhost.

For separate devices, configure the `ASTRA_API_URL` environment variable to point to the accessible backend chat endpoint.

## Security and Reliability

- API keys are stored in environment variables.
- Sensitive configuration files are excluded from Git.
- Input length validation.
- Request rate limiting.
- Limited conversation context.
- Temporary response caching.
- API error and timeout handling.

## Testing

The following scenarios have been tested:

- Single-player gameplay.
- Local two-player gameplay.
- Online multiplayer using two local game instances.
- Player-specific conversation memory.
- Dynamic game context updates.
- Conversation reset between matches.
- Gameplay input suppression.
- Backend caching and rate limiting.

Cross-device multiplayer connectivity and Godot 4.3 compatibility require additional verification.

## Developer

Masa Jaara

AI / LLM Integration – Group 7

Space Shooter 2P