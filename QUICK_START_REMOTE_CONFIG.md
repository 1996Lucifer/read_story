# Quick Start: Firebase Remote Config Setup

## Copy-Paste Template

1. **Open** `remote_config_stories_template.json` in this directory
2. **Copy** the entire contents (Ctrl+A, Ctrl+C / Cmd+A, Cmd+C)
3. **Go to** [Firebase Console](https://console.firebase.google.com/) → Your Project → Remote Config
4. **Click** "Add parameter" (or edit existing `stories` parameter)
5. **Set key** to: `stories`
6. **Paste** the copied JSON into the value field
7. **Click** "Save" then "Publish changes"
8. **Done!** Stories will appear in the app within 1 hour

## Template Contents

The template includes:
- ✅ 2 Sanskrit beginner stories
- ✅ 1 Sanskrit intermediate story  
- ✅ 1 Sanskrit advanced story
- ✅ 2 Hindi beginner stories
- ✅ 2 Hindi intermediate stories
- ✅ 2 Hindi advanced stories

**Total: 10 example stories** ready to use!

## Customizing

You can:
- **Add more stories** by adding new objects to the array
- **Remove stories** by deleting objects from the array
- **Modify existing stories** by editing their properties
- **Keep only your stories** by removing all template stories

## Important Notes

- Story `id` must be unique
- Use `"sanskrit"` or `"hindi"` for language
- Use `"beginner"`, `"intermediate"`, or `"advanced"` for difficulty
- All fields except `imageAsset` are required
- JSON must be valid (no trailing commas, proper quotes)

## Need Help?

See `FIREBASE_REMOTE_CONFIG_SETUP.md` for detailed documentation.
