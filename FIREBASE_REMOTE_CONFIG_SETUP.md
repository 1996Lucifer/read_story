# Firebase Remote Config Setup for Stories

This guide explains how to configure Firebase Remote Config to dynamically manage stories in the app.

## Overview

The app now supports fetching stories from Firebase Remote Config, allowing you to add, update, or remove stories without publishing a new app version. The app will automatically merge remote stories with local stories (remote stories take precedence).

## Setup Instructions

### 1. Enable Firebase Remote Config

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Navigate to **Remote Config** in the left sidebar
4. Click **Get Started** if you haven't enabled it yet

### 2. Add Stories Parameter

1. In Remote Config, click **Add parameter**
2. Set the parameter key to: `stories`
3. Set the default value to an empty JSON array: `[]`
4. Click **Save**

**Quick Start**: You can use the ready-made template file `remote_config_stories_template.json` in the project root. Simply:
   - Open the file and copy its contents
   - Paste it into the `stories` parameter value in Firebase Console
   - Modify or add stories as needed

### 3. Configure Stories JSON Format

The `stories` parameter should contain a JSON array of story objects. Each story object should follow this structure:

```json
[
  {
    "id": "unique_story_id",
    "title": "Story Title in Native Language",
    "titleTranslation": "Story Title in English",
    "language": "sanskrit",
    "difficulty": "beginner",
    "sentences": [
      "First sentence of the story",
      "Second sentence of the story",
      "Third sentence of the story"
    ],
    "description": "Optional description of the story",
    "imageAsset": "optional_image_path"
  }
]
```

### 4. Language Values

- `"sanskrit"` or `"sa"` for Sanskrit stories
- `"hindi"` or `"hi"` for Hindi stories

### 5. Difficulty Values

- `"beginner"` - Simple words, short sentences
- `"intermediate"` - Medium complexity
- `"advanced"` - Complex sentences, advanced concepts

### 6. Using the Template

A complete template JSON file is available at `remote_config_stories_template.json` in the project root. This template includes:
- Examples for both Sanskrit and Hindi
- Stories for all difficulty levels (beginner, intermediate, advanced)
- Properly formatted JSON ready to copy-paste

Simply copy the contents of `remote_config_stories_template.json` and paste it into the `stories` parameter value in Firebase Console.

### 7. Example Story Configuration

```json
[
  {
    "id": "remote_san_1",
    "title": "नवीन कथा",
    "titleTranslation": "New Story",
    "language": "sanskrit",
    "difficulty": "beginner",
    "sentences": [
      "एकः बालकः आसीत्",
      "सः विद्यालयं गच्छति",
      "सः पठति च लिखति च"
    ],
    "description": "A simple story about a child going to school"
  },
  {
    "id": "remote_hin_1",
    "title": "नई कहानी",
    "titleTranslation": "New Story",
    "language": "hindi",
    "difficulty": "intermediate",
    "sentences": [
      "एक बार एक राजा था",
      "वह बहुत दयालु था",
      "सभी लोग उसे प्यार करते थे"
    ],
    "description": "A story about a kind king"
  }
]
```

### 8. Publishing Changes

1. After adding/editing stories in Remote Config, click **Publish changes**
2. The app will fetch the new stories within 1 hour (or immediately if you force refresh)
3. Stories are cached locally for 24 hours for offline access

## How It Works

1. **Initialization**: When the app starts, `StoryService` initializes Firebase Remote Config
2. **Fetching**: Stories are fetched from Remote Config with a 1-hour minimum fetch interval
3. **Caching**: Stories are cached locally for 24 hours to support offline access
4. **Merging**: Remote stories are merged with local stories (remote stories override local ones with the same ID)
5. **Fallback**: If Remote Config is unavailable, the app falls back to local stories

## Testing

1. Add a test story to Remote Config
2. Publish the changes
3. Force close and reopen the app (or wait up to 1 hour)
4. The new story should appear in the story selection screen

## Notes

- Story IDs must be unique. Remote stories with the same ID as local stories will replace the local version
- The app will continue to work offline using cached stories
- Changes take effect within 1 hour by default, or immediately if you call `refreshStories()`
- Empty or invalid JSON will result in using only local stories

## Troubleshooting

- **Stories not appearing**: Check that the JSON is valid and the parameter key is exactly `stories`
- **App crashes**: Verify the JSON structure matches the expected format
- **Stories not updating**: The app caches stories for 1 hour. Wait or force refresh
- **Offline issues**: Cached stories are available for 24 hours after last fetch
