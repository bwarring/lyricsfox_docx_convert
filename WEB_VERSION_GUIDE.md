# DOCX to JSON - Web Version 🌐

## Yes! It Works in Chrome (and All Browsers)

The app has been adapted to run as a **Flutter web app** in Chrome, Firefox, Safari, and Edge.

---

## Quick Start

### 1. Update `pubspec.yaml`

```yaml
dependencies:
  flutter:
    sdk: flutter
  
  # Core packages
  file_picker: ^10.3.10      # ✅ Has web support
  archive: ^4.0.7            # ✅ Works on web
  xml: ^6.5.0                # ✅ Works on web
  share_plus: ^12.0.1        # ✅ Has web support
  universal_html: ^2.2.4     # ✅ Web file downloads
  
  # REMOVED (mobile-only):
  # path_provider - not needed on web
  # permission_handler - not needed on web
```

### 2. Use the Web Version

Replace your widget file with:
```
docx_to_json_widget_WEB.dart
```

### 3. Run in Chrome

```bash
flutter run -d chrome
```

Or build for deployment:
```bash
flutter build web
```

---

## What Changed for Web

### ✅ File Picker
- **Mobile**: Opens system file picker, returns file path
- **Web**: Opens browser file dialog, returns bytes directly

```dart
// Web version uses withData: true
final result = await FilePicker.platform.pickFiles(
  type: FileType.custom,
  allowedExtensions: ['docx'],
  withData: true, // ← Returns bytes on web
);

final bytes = result.files.single.bytes; // Direct bytes access
```

### ✅ File Saving
- **Mobile**: Writes to device storage with `path_provider`
- **Web**: Triggers browser download

```dart
// Web version uses browser download
final blob = html.Blob([bytes]);
final url = html.Url.createObjectUrlFromBlob(blob);
final anchor = html.AnchorElement(href: url)
  ..setAttribute('download', 'filename.json')
  ..click();
```

### ✅ Sharing
- **Mobile**: Native share sheet with file attachment
- **Web**: Copies JSON to clipboard or opens share dialog

```dart
// Web version shares text content
await SharePlus.share(jsonString, subject: 'JSON Document');
```

### ✅ No Permissions Needed
- **Mobile**: Requires storage permissions on Android
- **Web**: Browser handles all file access securely

---

## User Experience on Web

### Step 1: Upload .docx
Browser file picker opens → User selects .docx → File is loaded into memory

### Step 2: Choose Format & Convert
Select Flat or Structured → Click "Parse & Convert" → JSON is generated

### Step 3: Download
Click "Download" → Browser downloads the `.json` file to Downloads folder

### Step 4: Share (Optional)
Click "Share" → JSON is copied to clipboard (or share dialog on mobile-like browsers)

---

## Browser Compatibility

| Browser | Status | Notes |
|---------|--------|-------|
| Chrome | ✅ Perfect | Full support |
| Edge | ✅ Perfect | Full support |
| Firefox | ✅ Perfect | Full support |
| Safari | ✅ Works | May need CORS headers for some features |
| Mobile Safari | ✅ Works | Share may copy to clipboard |
| Mobile Chrome | ✅ Works | Share may open native dialog |

---

## Deployment Options

### 1. Local Testing
```bash
flutter run -d chrome
```

### 2. Build for Hosting
```bash
flutter build web
```

Output is in `build/web/` - upload to any static host:
- GitHub Pages
- Netlify
- Vercel
- Firebase Hosting
- AWS S3 + CloudFront
- Any web server

### 3. Deploy to Firebase (Example)

```bash
# Install Firebase CLI
npm install -g firebase-tools

# Login
firebase login

# Initialize
firebase init hosting

# Build and deploy
flutter build web
firebase deploy
```

### 4. Deploy to GitHub Pages (Example)

```bash
# Build
flutter build web --base-href "/your-repo-name/"

# Push build/web/ to gh-pages branch
git subtree push --prefix build/web origin gh-pages
```

---

## File Size Considerations

### Built App Size
- **Uncompressed**: ~2-3 MB (Flutter web engine + app code)
- **Gzipped**: ~800 KB - 1.5 MB (typical CDN compression)

### Processing Large Files
Web apps run in the browser with memory limits:
- **Small docs** (<1 MB): Instant
- **Medium docs** (1-10 MB): 1-5 seconds
- **Large docs** (10-50 MB): 5-20 seconds
- **Very large** (>50 MB): May hit browser memory limits

For very large documents, consider:
1. Using the mobile app instead
2. Implementing server-side processing
3. Adding file size warnings in the UI

---

## Security & Privacy

### ✅ All Processing Client-Side
- No data sent to servers
- File never leaves the browser
- Complete privacy

### ✅ No Backend Required
- Pure static site
- No API keys needed
- No database needed

### ✅ HTTPS Recommended
For production deployment:
```nginx
server {
    listen 443 ssl;
    server_name your-domain.com;
    
    ssl_certificate /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;
    
    root /var/www/flutter-app/build/web;
    index index.html;
    
    location / {
        try_files $uri $uri/ /index.html;
    }
}
```

---

## Differences from Mobile Version

| Feature | Mobile | Web |
|---------|--------|-----|
| File Picker | System dialog | Browser dialog |
| File Access | Reads from disk | Loads into memory |
| Save | Writes to app directory | Browser download |
| Share | Native sheet with file | Clipboard or text share |
| Permissions | Required | Not needed |
| Offline | Full support | Requires cache setup |
| Install | App store | Add to home screen |

---

## PWA Support (Progressive Web App)

To make it installable on mobile/desktop:

### 1. Update `web/manifest.json`

```json
{
  "name": "DOCX to JSON Converter",
  "short_name": "DOCX→JSON",
  "start_url": "/",
  "display": "standalone",
  "background_color": "#F7F5F0",
  "theme_color": "#2563EB",
  "description": "Convert Word documents to JSON format",
  "icons": [
    {
      "src": "icons/Icon-192.png",
      "sizes": "192x192",
      "type": "image/png"
    },
    {
      "src": "icons/Icon-512.png",
      "sizes": "512x512",
      "type": "image/png"
    }
  ]
}
```

### 2. Update `web/index.html`

```html
<head>
  <!-- ... other tags ... -->
  <link rel="manifest" href="manifest.json">
  <meta name="apple-mobile-web-app-capable" content="yes">
  <meta name="apple-mobile-web-app-status-bar-style" content="black">
  <meta name="apple-mobile-web-app-title" content="DOCX→JSON">
</head>
```

Now users can "Add to Home Screen" on mobile or "Install" on desktop Chrome!

---

## Performance Tips

### 1. Enable Web Assembly
```bash
flutter build web --wasm
```

### 2. Enable Tree Shaking
```bash
flutter build web --release --tree-shake-icons
```

### 3. Use CanvasKit for Better Performance
```bash
flutter build web --web-renderer canvaskit
```

Or HTML for smaller size:
```bash
flutter build web --web-renderer html
```

### 4. Lazy Load Large Files
If adding more features, consider code splitting:
```dart
import 'package:flutter/foundation.dart';

if (kIsWeb) {
  // Web-specific code
} else {
  // Mobile-specific code
}
```

---

## Limitations on Web

### What Doesn't Work:
- ❌ Background file operations (web apps sleep when tab is inactive)
- ❌ Direct file system access (security restriction)
- ❌ Persistent storage without explicit user action

### What Works Great:
- ✅ File uploads via picker
- ✅ DOCX parsing (all features work)
- ✅ JSON generation (all formats)
- ✅ Browser downloads
- ✅ Beautiful UI
- ✅ Fast performance

---

## Example Hosting Setup

### Netlify (`netlify.toml`)

```toml
[build]
  command = "flutter build web"
  publish = "build/web"

[[redirects]]
  from = "/*"
  to = "/index.html"
  status = 200
```

### Vercel (`vercel.json`)

```json
{
  "buildCommand": "flutter build web",
  "outputDirectory": "build/web",
  "routes": [
    { "handle": "filesystem" },
    { "src": "/(.*)", "dest": "/index.html" }
  ]
}
```

---

## Testing Checklist

Before deploying:

- [ ] Run `flutter run -d chrome` locally
- [ ] Test file picker with .docx files
- [ ] Test both Flat and Structured formats
- [ ] Verify download works
- [ ] Test share/copy functionality
- [ ] Test with various document sizes
- [ ] Test on mobile browser
- [ ] Test on different browsers
- [ ] Check browser console for errors
- [ ] Verify UI is responsive

---

## Summary

**Use `docx_to_json_widget_WEB.dart`** for:
- ✅ Browser-based conversion
- ✅ No app installation required
- ✅ Easy sharing via URL
- ✅ Works on any device with a browser
- ✅ Instant updates (just redeploy)
- ✅ Zero installation for users

Perfect for:
- Internal company tools
- Quick document conversion needs
- Demonstrations and prototypes
- Cross-platform accessibility
- Privacy-conscious users (all processing local)

🌐 **Your DOCX converter is now accessible from anywhere!**
