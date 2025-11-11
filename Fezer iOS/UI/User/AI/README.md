# AI Control Module

This module enables natural language control of the Fezer app using Google's Gemini AI.

## Features

- **Create Projects**: "Create a project called 'Downtown Office' at 123 Main St"
- **Create Tasks**: "Create a task 'Install windows' in the Downtown Office project"
- **Assign Tasks**: "Assign 'Install windows' to John Smith"

## Configuration

API keys are stored in `Info.plist` to avoid hardcoding:

1. Open `Fezer-Info.plist`
2. Ensure these keys exist:
   - `GEMINI_API_KEY`: Your Gemini API key
   - `GEMINI_PROJECT_ID`: Your Gemini project ID

**Security Note**: For production, consider:
- Moving keys to environment variables
- Using a secure config service
- Adding `Info.plist` to `.gitignore` if it contains sensitive keys

## Architecture

- `AIConfig.swift`: Secure API key configuration
- `AIControlService.swift`: Main AI service, handles Gemini API calls
- `AICommandExecutor.swift`: Parses and executes commands (create project, task, assign)
- `AIView.swift`: User interface for AI interactions

## Usage

The AI understands natural language commands. Examples:

- "Create a project at 456 Oak Avenue called New Building"
- "Add a task to paint the walls in the New Building project"
- "Assign the paint task to Jane Doe"
- "Create a high priority task to fix the roof at 456 Oak Avenue and assign it to Mike Johnson"

## Error Handling

The service handles:
- Missing API configuration
- Invalid commands
- Project/task/user not found
- Network errors

All errors are returned as user-friendly messages.
