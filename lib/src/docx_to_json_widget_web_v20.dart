// docx_to_json_widget_web.dart
//
// Flutter widget that finds, imports, parses, and translates a Microsoft Word
// (.docx) document into a structured JSON file — then downloads it.
//
// WEB VERSION - Compatible with Chrome, Firefox, Safari, Edge
//
// ─── DEPENDENCIES ──────────────────────────────────────────────────────────
// Add these to pubspec.yaml:
//
//   dependencies:
//     flutter:
//       sdk: flutter
//     file_picker: ^10.3.10        # pick .docx from browser
//     archive: ^4.0.7              # unzip the .docx (it's a ZIP archive)
//     xml: ^6.5.0                  # parse word/document.xml
//     universal_html: ^2.2.4       # web file downloads
//     share_plus: ^12.0.1          # share on web (opens share dialog)
//
// ─── WEB SETUP ────────────────────────────────────────────────────────────
// No special setup needed! Just run:
//   flutter run -d chrome
// ───────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:universal_html/html.dart' as html;
import 'package:xml/xml.dart';

// ═══════════════════════════════════════════════════════════════════════════
// ENTRY POINT — wrap in your own app or drop into an existing route
// ═══════════════════════════════════════════════════════════════════════════
// void main() {
//   runApp(
//     MaterialApp(
//       title: 'DOCX → JSON',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(useMaterial3: true),
//       home: const DocxToJsonWidget(),
//     ),
//   );
// }

// ═══════════════════════════════════════════════════════════════════════════
// MAIN WIDGET
// ═══════════════════════════════════════════════════════════════════════════
class DocxToJsonWidget extends StatefulWidget {
  const DocxToJsonWidget({super.key});

  @override
  State<DocxToJsonWidget> createState() => _DocxToJsonWidgetState();
}

class _DocxToJsonWidgetState extends State<DocxToJsonWidget>
    with TickerProviderStateMixin {
  // ── State ─────────────────────────────────────────────────────────────────
  _AppState _state = _AppState.idle;
  String? _docxPath;
  Uint8List? _docxBytes; // Store bytes for web
  String? _docxFileName; // Store filename for web
  String? _jsonPath;
  String? _errorMessage;
  DocxDocument? _parsed;
  _JsonFormat _jsonFormat = _JsonFormat.flat; // flat or structured

  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── Palette & Typography ───────────────────────────────────────────────────
  static const _ink = Color(0xFF0D0D12);
  static const _canvas = Color(0xFFF7F5F0);
  static const _accent = Color(0xFF2563EB);
  static const _accentSoft = Color(0xFFDBE9FE);
  static const _success = Color(0xFF059669);
  static const _successSoft = Color(0xFFD1FAE5);
  static const _warn = Color(0xFFDC2626);
  static const _warnSoft = Color(0xFFFEE2E2);
  static const _border = Color(0xFFE2DDD6);

  // static const _fontDisplay = TextStyle(
  //   fontFamily: 'Georgia',
  //   fontSize: 26,
  //   fontWeight: FontWeight.w700,
  //   letterSpacing: -0.5,
  //   color: _ink,
  // );
  static const _fontLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.8,
    color: Color(0xFF6B6B7A),
  );
  static const _fontMono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    color: Color(0xFF374151),
    height: 1.6,
  );

  // ── Main Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildStepCard(
                    step: '01',
                    title: 'Select Document',
                    subtitle: 'Choose any .docx file from your device',
                    child: _buildPickerSection(),
                  ),
                  const SizedBox(height: 16),
                  _buildStepCard(
                    step: '02',
                    title: 'Parse & Convert',
                    subtitle: 'Translates Word XML structure into JSON',
                    child: _buildConvertSection(),
                  ),
                  const SizedBox(height: 16),
                  _buildStepCard(
                    step: '03',
                    title: 'Save & Export',
                    subtitle: 'Writes a structured .json file to disk',
                    child: _buildExportSection(),
                  ),
                  if (_parsed != null) ...[
                    const SizedBox(height: 24),
                    _buildPreviewCard(),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    _buildErrorBanner(),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
      decoration: const BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.transform_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'DOCX → JSON',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Translate Word\ndocuments to JSON.',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontSize: 30,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.2,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Extracts paragraphs, headings, tables, lists, and metadata'
            ' into a clean, portable JSON structure.',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF94939F),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ── Step Card shell ────────────────────────────────────────────────────────
  Widget _buildStepCard({
    required String step,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _accentSoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(step, style: _fontLabel.copyWith(color: _accent)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // ── Step 1 — Picker ────────────────────────────────────────────────────────
  Widget _buildPickerSection() {
    final hasFile = _docxPath != null;
    return Column(
      children: [
        GestureDetector(
          onTap: _state == _AppState.busy ? null : _pickFile,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: hasFile ? _accentSoft : const Color(0xFFF9F9F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasFile ? _accent : _border,
                width: hasFile ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasFile
                      ? Icons.description_rounded
                      : Icons.file_upload_outlined,
                  color: hasFile ? _accent : const Color(0xFF9CA3AF),
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasFile ? _docxPath! : 'Tap to browse files',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: hasFile ? _accent : const Color(0xFF6B7280),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hasFile)
                        const Text(
                          'File loaded in browser memory',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF9CA3AF),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        const Text(
                          '.docx files only',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFBBB9B4),
                          ),
                        ),
                    ],
                  ),
                ),
                if (hasFile)
                  IconButton(
                    onPressed: _reset,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF9CA3AF),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Step 2 — Convert ───────────────────────────────────────────────────────
  Widget _buildConvertSection() {
    final canConvert = _docxPath != null && _state != _AppState.busy;
    return Column(
      children: [
        // Format Selector
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9F9F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Output Format',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Color(0xFF6B6B7A),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _FormatOption(
                      label: 'Flat',
                      description: '{"data": "text..."}',
                      selected: _jsonFormat == _JsonFormat.flat,
                      onTap: () =>
                          setState(() => _jsonFormat = _JsonFormat.flat),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FormatOption(
                      label: 'Structured',
                      description: 'Full metadata & formatting',
                      selected: _jsonFormat == _JsonFormat.structured,
                      onTap: () =>
                          setState(() => _jsonFormat = _JsonFormat.structured),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_state == _AppState.busy)
          ScaleTransition(
            scale: _pulseAnim,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: _accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(_accent),
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Parsing document…',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _accent,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canConvert ? _convertToJson : null,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                disabledBackgroundColor: _border,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text(
                'Parse & Convert',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        if (_parsed != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _successSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: _success,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Found ${_parsed!.body.length} block(s) · '
                    '${_parsed!.tables.length} table(s) · '
                    '${_parsed!.metadata.length} metadata field(s)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: _success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ── Step 3 — Export ────────────────────────────────────────────────────────
  Widget _buildExportSection() {
    final canSave = _parsed != null && _state != _AppState.busy;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canSave ? _saveJson : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: _accent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text(
                  'Download',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _parsed != null ? _shareJson : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _success,
                  disabledBackgroundColor: _border,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 17),
                label: const Text(
                  'Share',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        if (_jsonPath != null) ...[
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _shareJson,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _successSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _success.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.folder_open_rounded,
                    color: _success,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'File saved',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _success,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          _jsonPath!,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF047857),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── JSON Preview ───────────────────────────────────────────────────────────
  Widget _buildPreviewCard() {
    final preview = _buildJsonPreview();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('PREVIEW', style: _fontLabel),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0D0D12),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(16),
          width: double.infinity,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              preview,
              style: _fontMono.copyWith(color: const Color(0xFF86EFAC)),
            ),
          ),
        ),
      ],
    );
  }

  // ── Error Banner ───────────────────────────────────────────────────────────
  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _warnSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _warn.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: _warn, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(fontSize: 12, color: _warn),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _errorMessage = null),
            icon: const Icon(Icons.close_rounded, size: 16, color: _warn),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // LOGIC
  // ═════════════════════════════════════════════════════════════════════════

  /// Step 1 — Open the file picker (web-compatible)
  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['docx'],
        withData: true, // Web needs bytes directly
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      setState(() {
        _docxPath = file.name; // Use name as display path on web
        _docxBytes = file.bytes; // Store bytes
        _docxFileName = file.name; // Store filename
        _parsed = null;
        _jsonPath = null;
        _errorMessage = null;
        _state = _AppState.idle;
      });
    } catch (e) {
      _setError('Could not open file picker: $e');
    }
  }

  /// Step 2 — Parse the .docx bytes to produce a [DocxDocument]
  Future<void> _convertToJson() async {
    if (_docxBytes == null) return;
    setState(() {
      _state = _AppState.busy;
      _errorMessage = null;
      _parsed = null;
    });

    try {
      final doc = await DocxParser.parse(_docxBytes!);
      setState(() {
        _parsed = doc;
        _state = _AppState.done;
      });
    } catch (e, st) {
      debugPrint('$e\n$st');
      _setError('Parsing failed: $e');
    }
  }

  /// Step 3a — Trigger browser download of JSON file
  Future<void> _saveJson() async {
    if (_parsed == null || _docxFileName == null) return;
    setState(() => _state = _AppState.busy);

    try {
      final base = _docxFileName!.replaceAll('.docx', '');
      final suffix = _jsonFormat == _JsonFormat.flat ? '_flat' : '_structured';
      final fileName = '$base$suffix.json';

      // Use the selected format
      final jsonData = _jsonFormat == _JsonFormat.flat
          ? _parsed!.toFlatJson()
          : _parsed!.toJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonData);

      // Trigger browser download
      final bytes = utf8.encode(jsonString);
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..click();
      html.Url.revokeObjectUrl(url);

      setState(() {
        _jsonPath = fileName; // Store filename for display
        _state = _AppState.done;
      });

      _showSnack('Downloaded $fileName');
    } catch (e) {
      _setError('Download failed: $e');
    }
  }

  /// Step 3b — Share the JSON (on web, this copies to clipboard or opens share dialog)
  Future<void> _shareJson() async {
    if (_parsed == null) return;

    try {
      // Generate JSON
      final jsonData = _jsonFormat == _JsonFormat.flat
          ? _parsed!.toFlatJson()
          : _parsed!.toJson();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonData);

      // Use the new SharePlus API
      await SharePlus.instance.share(
        ShareParams(text: jsonString, subject: 'Converted JSON Document'),
      );
      _showSnack('JSON content shared/copied');
    } catch (e) {
      _setError('Share failed: $e');
    }
  }

  /// Reset all state
  void _reset() {
    setState(() {
      _docxPath = null;
      _docxBytes = null;
      _docxFileName = null;
      _parsed = null;
      _jsonPath = null;
      _errorMessage = null;
      _state = _AppState.idle;
    });
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  void _setError(String msg) => setState(() {
    _errorMessage = msg;
    _state = _AppState.idle;
  });

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  String _buildJsonPreview() {
    if (_parsed == null) return '';
    final json = _jsonFormat == _JsonFormat.flat
        ? _parsed!.toFlatJson()
        : _parsed!.toJson();
    final raw = const JsonEncoder.withIndent('  ').convert(json);
    final lines = raw.split('\n');
    if (lines.length <= 30) return raw;
    return '${lines.take(30).join('\n')}\n  … (${lines.length - 30} more lines)';
  }
}

// ── Format Option Widget ───────────────────────────────────────────────────
class _FormatOption extends StatelessWidget {
  const _FormatOption({
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDBE9FE) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? const Color(0xFF2563EB) : const Color(0xFFE2DDD6),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: selected
                      ? const Color(0xFF2563EB)
                      : const Color(0xFF9CA3AF),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? const Color(0xFF2563EB)
                        : const Color(0xFF374151),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// STATE ENUM
// ═══════════════════════════════════════════════════════════════════════════
enum _AppState { idle, busy, done }

enum _JsonFormat { flat, structured }

// ═══════════════════════════════════════════════════════════════════════════
// DATA MODELS
// ═══════════════════════════════════════════════════════════════════════════

/// Represents the full parsed content of a .docx file.
class DocxDocument {
  const DocxDocument({
    required this.metadata,
    required this.body,
    required this.tables,
  });

  final Map<String, String> metadata;

  /// Paragraphs, headings, and list items — in document order.
  final List<DocxBlock> body;

  /// All tables extracted from the document.
  final List<DocxTable> tables;

  Map<String, dynamic> toJson() => {
    'metadata': metadata,
    'body': body.map((b) => b.toJson()).toList(),
    'tables': tables.map((t) => t.toJson()).toList(),
  };

  /// Convert to flat {"data": "..."} format with all text content
  Map<String, dynamic> toFlatJson() {
    final buffer = StringBuffer();

    // Add metadata as a header if it exists
    if (metadata.isNotEmpty) {
      buffer.writeln('Document Information:');
      metadata.forEach((key, value) {
        buffer.writeln('$key: $value');
      });
      buffer.writeln();
    }

    // Add all body content
    for (final block in body) {
      if (block.type == 'table') {
        // Find the corresponding table
        final tableMatch = RegExp(r'Table: (\d+) rows').firstMatch(block.text);
        if (tableMatch != null) {
          final tableIndex = tables.length - 1; // Simplified - gets last table
          if (tableIndex >= 0 && tableIndex < tables.length) {
            buffer.writeln('\n--- Table ---');
            for (final row in tables[tableIndex].rows) {
              buffer.writeln(row.join(' | '));
            }
            buffer.writeln('--- End Table ---\n');
          }
        }
      } else {
        // Regular content block
        if (block.type == 'heading') {
          buffer.writeln('\n${'#' * (block.level ?? 1)} ${block.text}\n');
        } else if (block.type == 'list_item') {
          final indent = '  ' * (block.level ?? 0);
          final bullet = block.listType == 'bullet'
              ? '•'
              : '${(block.level ?? 0) + 1}.';
          buffer.writeln('$indent$bullet ${block.text}');
        } else {
          // Paragraph - preserve blank lines by writing even if empty
          if (block.text.isEmpty) {
            buffer.writeln(); // Empty line for blank paragraph
          } else {
            buffer.writeln(block.text);
          }
        }
      }
    }

    return {'data': buffer.toString()};
  }
}

/// A single content block (paragraph / heading / list item).
class DocxBlock {
  const DocxBlock({
    required this.type,
    required this.text,
    this.style,
    this.level,
    this.listType,
    this.runs = const [],
  });

  final String type; // 'paragraph' | 'heading' | 'list_item'
  final String text; // plain-text content
  final String? style; // e.g. 'Heading1', 'Normal'
  final int? level; // heading level (1-9) or list indent level
  final String? listType; // 'bullet' | 'numbered'
  final List<DocxRun> runs;

  Map<String, dynamic> toJson() => {
    'type': type,
    if (style != null) 'style': style,
    if (level != null) 'level': level,
    if (listType != null) 'list_type': listType,
    'text': text,
    'runs': runs.map((r) => r.toJson()).toList(),
  };
}

/// A single text run with its formatting flags.
class DocxRun {
  const DocxRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.fontSize,
    this.color,
  });

  final String text;
  final bool bold, italic, underline, strike;
  final int? fontSize; // half-points (Word unit) → divide by 2 for pt
  final String? color; // hex RRGGBB

  Map<String, dynamic> toJson() => {
    'text': text,
    if (bold) 'bold': true,
    if (italic) 'italic': true,
    if (underline) 'underline': true,
    if (strike) 'strike': true,
    if (fontSize != null) 'font_size_pt': fontSize! / 2,
    if (color != null) 'color': '#$color',
  };
}

/// A table extracted from the document.
class DocxTable {
  const DocxTable({required this.rows});
  final List<List<String>> rows; // rows → cells (plain text)

  Map<String, dynamic> toJson() => {
    'rows': rows.map((r) => {'cells': r}).toList(),
  };
}

// ═══════════════════════════════════════════════════════════════════════════
// PARSER
// ═══════════════════════════════════════════════════════════════════════════

/// Parses a .docx byte array and returns a [DocxDocument].
///
/// A .docx file is a ZIP archive whose primary content lives in:
///   • word/document.xml   — body content
///   • docProps/core.xml   — author, created, modified, …
///   • docProps/app.xml    — application name, company, …
class DocxParser {
  // Word Processing ML namespace prefix used throughout OOXML
  static const _w =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

  static Future<DocxDocument> parse(Uint8List bytes) async {
    // 1. Unzip -----------------------------------------------------------
    final archive = ZipDecoder().decodeBytes(bytes);

    String? readFile(String name) {
      final file = archive.findFile(name);
      if (file == null || !file.isFile) return null;
      return utf8.decode(file.content as List<int>);
    }

    // 2. Metadata --------------------------------------------------------
    final metadata = <String, String>{};
    final coreXml = readFile('docProps/core.xml');
    if (coreXml != null) {
      final doc = XmlDocument.parse(coreXml);
      void pick(String tag, String key) {
        final el = doc.findAllElements(tag).firstOrNull;
        if (el != null) metadata[key] = el.innerText;
      }

      pick('dc:creator', 'author');
      pick('cp:lastModifiedBy', 'last_modified_by');
      pick('dcterms:created', 'created');
      pick('dcterms:modified', 'modified');
      pick('cp:revision', 'revision');
    }
    final appXml = readFile('docProps/app.xml');
    if (appXml != null) {
      final doc = XmlDocument.parse(appXml);
      final app = doc.findAllElements('Application').firstOrNull;
      if (app != null) metadata['application'] = app.innerText;
    }

    // 3. Body ------------------------------------------------------------
    final docXml = readFile('word/document.xml');
    if (docXml == null) {
      throw const FormatException('word/document.xml not found');
    }

    final xmlDoc = XmlDocument.parse(docXml);
    final body = <DocxBlock>[];
    final tables = <DocxTable>[];

    // Numbering definitions (for list detection)
    final numXml = readFile('word/numbering.xml');
    final numDefs = numXml != null ? _parseNumDefs(numXml) : <String, String>{};

    final bodyEl =
        xmlDoc.findAllElements('w:body').firstOrNull ??
        xmlDoc.findAllElements('body').firstOrNull;

    if (bodyEl != null) {
      for (final child in bodyEl.childElements) {
        final localName = child.localName;

        if (localName == 'p') {
          final block = _parseParagraph(child, numDefs);
          if (block != null) body.add(block);
        } else if (localName == 'tbl') {
          final tbl = _parseTable(child);
          tables.add(tbl);
          // Also add a placeholder block so position is preserved
          body.add(
            DocxBlock(
              type: 'table',
              text:
                  '[Table: ${tbl.rows.length} rows × '
                  '${tbl.rows.isEmpty ? 0 : tbl.rows.first.length} cols]',
            ),
          );
        }
      }
    }

    return DocxDocument(metadata: metadata, body: body, tables: tables);
  }

  // ── Numbering definitions ─────────────────────────────────────────────────
  static Map<String, String> _parseNumDefs(String xml) {
    final result = <String, String>{}; // numId → 'bullet'|'numbered'
    try {
      final doc = XmlDocument.parse(xml);
      // abstractNum: map abstractNumId → type
      final abstractTypes = <String, String>{};
      for (final an in doc.findAllElements('w:abstractNum')) {
        final id = an.getAttribute('w:abstractNumId') ?? '';
        final fmt =
            an.findAllElements('w:numFmt').firstOrNull?.getAttribute('w:val') ??
            '';
        abstractTypes[id] = fmt == 'bullet' ? 'bullet' : 'numbered';
      }
      // num: map numId → abstractNumId
      for (final n in doc.findAllElements('w:num')) {
        final numId = n.getAttribute('w:numId') ?? '';
        final absId =
            n
                .findAllElements('w:abstractNumId')
                .firstOrNull
                ?.getAttribute('w:val') ??
            '';
        result[numId] = abstractTypes[absId] ?? 'numbered';
      }
    } catch (_) {}
    return result;
  }

  // ── Paragraph ─────────────────────────────────────────────────────────────
  static DocxBlock? _parseParagraph(XmlElement p, Map<String, String> numDefs) {
    final pPr = p.findElements('w:pPr').firstOrNull;
    final styleId = pPr
        ?.findElements('w:pStyle')
        .firstOrNull
        ?.getAttribute('w:val');

    // List detection
    String? listType;
    int? listLevel;
    final numPr = pPr?.findElements('w:numPr').firstOrNull;
    if (numPr != null) {
      final numId = numPr
          .findElements('w:numId')
          .firstOrNull
          ?.getAttribute('w:val');
      final ilvl = numPr
          .findElements('w:ilvl')
          .firstOrNull
          ?.getAttribute('w:val');
      listType = numDefs[numId] ?? 'bullet';
      listLevel = ilvl != null ? int.tryParse(ilvl) : 0;
    }

    // Heading detection
    String type = 'paragraph';
    int? headingLevel;
    if (styleId != null) {
      final match = RegExp(r'^[Hh]eading(\d)').firstMatch(styleId);
      if (match != null) {
        type = 'heading';
        headingLevel = int.tryParse(match.group(1) ?? '1');
      } else if (listType != null) {
        type = 'list_item';
      }
    } else if (listType != null) {
      type = 'list_item';
    }

    // Runs
    final runs = <DocxRun>[];
    final textBuf = StringBuffer();

    for (final r in p.findAllElements('w:r')) {
      final rPr = r.findElements('w:rPr').firstOrNull;
      final bold = rPr?.findElements('w:b').isNotEmpty ?? false;
      final italic = rPr?.findElements('w:i').isNotEmpty ?? false;
      final underline =
          rPr?.findElements('w:u').firstOrNull?.getAttribute('w:val') !=
              'none' &&
          (rPr?.findElements('w:u').isNotEmpty ?? false);
      final strike = rPr?.findElements('w:strike').isNotEmpty ?? false;
      final fontSize = int.tryParse(
        rPr?.findElements('w:sz').firstOrNull?.getAttribute('w:val') ?? '',
      );
      final color = rPr
          ?.findElements('w:color')
          .firstOrNull
          ?.getAttribute('w:val');

      final textParts = <String>[];
      for (final t in r.findAllElements('w:t')) {
        textParts.add(t.innerText);
      }
      // Handle <w:tab> as a tab character
      for (final _ in r.findAllElements('w:tab')) {
        textParts.add('\t');
      }
      // Handle line breaks
      for (final _ in r.findAllElements('w:br')) {
        textParts.add('\n');
      }

      final runText = textParts.join();
      if (runText.isNotEmpty) {
        textBuf.write(runText);
        runs.add(
          DocxRun(
            text: runText,
            bold: bold,
            italic: italic,
            underline: underline,
            strike: strike,
            fontSize: fontSize,
            color: (color == null || color == 'auto') ? null : color,
          ),
        );
      }
    }

    final text = textBuf.toString();
    // KEEP EMPTY PARAGRAPHS - they represent blank lines in the document

    return DocxBlock(
      type: type,
      text: text,
      style: styleId,
      level: headingLevel ?? listLevel,
      listType: listType,
      runs: runs,
    );
  }

  // ── Table ─────────────────────────────────────────────────────────────────
  static DocxTable _parseTable(XmlElement tbl) {
    final rows = <List<String>>[];
    for (final tr in tbl.findAllElements('w:tr')) {
      final cells = <String>[];
      for (final tc in tr.findAllElements('w:tc')) {
        final cellText = tc
            .findAllElements('w:t')
            .map((t) => t.innerText)
            .join(' ')
            .trim();
        cells.add(cellText);
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    return DocxTable(rows: rows);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// EXTENSIONS
// ═══════════════════════════════════════════════════════════════════════════
extension _IterableExt<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
