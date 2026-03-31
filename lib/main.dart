import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const HashFingerprintAnalyzerApp());
}

class HashFingerprintAnalyzerApp extends StatelessWidget {
  const HashFingerprintAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0B1020);
    const panel = Color(0xFF121936);
    const accent = Color(0xFF25C2A0);

    return MaterialApp(
      title: 'Hash Fingerprint Analyzer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: Color(0xFF4A9EFF),
          surface: panel,
        ),
        cardTheme: const CardThemeData(
          color: panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0E1530),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: accent, width: 1.3),
          ),
        ),
      ),
      home: const AnalyzerPage(),
    );
  }
}

class AnalyzerPage extends StatefulWidget {
  const AnalyzerPage({super.key});

  @override
  State<AnalyzerPage> createState() => _AnalyzerPageState();
}

class _AnalyzerPageState extends State<AnalyzerPage>
    with SingleTickerProviderStateMixin {
  final SpectrogramEngine _engine = SpectrogramEngine();
  final CommonFingerprintFinder _finder = CommonFingerprintFinder();

  late final TabController _tabs;
  final TextEditingController _inputController = TextEditingController(
    text:
        'Paste your hex payloads here.\n'
        'Use one hex string per line or a single long sequence.\n'
        'Example: 248036ef6a523e210c91fd26',
  );

  final Map<String, TextEditingController> _paramControllers = {
    'nperseg': TextEditingController(text: '32'),
    'noverlap': TextEditingController(text: '24'),
    'fan': TextEditingController(text: '10'),
    'minDt': TextEditingController(text: '1'),
    'maxDt': TextEditingController(text: '50'),
    'peakNb': TextEditingController(text: '15'),
    'minOcc': TextEditingController(text: '2'),
  };

  List<AnalysisResult> _analyses = [];
  List<String> _dataLabels = [];
  List<MapEntry<String, CommonFingerprintInfo>> _commonFingerprints = [];
  List<List<double>> _similarityMatrix = [];
  String _status = 'Ready. Paste hex data and start analysis.';
  final StringBuffer _console = StringBuffer();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _inputController.dispose();
    for (final c in _paramControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final latest = _analyses.isNotEmpty ? _analyses.last : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hash Fingerprint Analyzer'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    _buildTopPanel(context),
                    const SizedBox(height: 10),
                    TabBar(
                      controller: _tabs,
                      isScrollable: true,
                      tabs: const [
                        Tab(text: 'Spectrogram'),
                        Tab(text: 'Peaks & Fingerprints'),
                        Tab(text: 'Common Fingerprints'),
                        Tab(text: 'Geometry & Similarity'),
                        Tab(text: 'Console'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [
                          _buildSpectrogramTab(latest),
                          _buildPeaksTab(latest),
                          _buildCommonTab(),
                          _buildGeometryTab(),
                          _buildConsoleTab(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              color: const Color(0xFF0E1530),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(_status, style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopPanel(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 1000;

    return isCompact
        ? Column(
            children: [
              _buildInputCard(),
              const SizedBox(height: 10),
              _buildControlCard(),
            ],
          )
        : Row(
            children: [
              Expanded(flex: 2, child: _buildInputCard()),
              const SizedBox(width: 10),
              Expanded(child: _buildControlCard()),
            ],
          );
  }

  Widget _buildInputCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hex Input',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 150,
              child: TextField(
                controller: _inputController,
                maxLines: null,
                expands: true,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  hintText: 'One hex string per line',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlCard() {
    Widget numberField(String label, String key) {
      return Row(
        children: [
          SizedBox(width: 110, child: Text(label)),
          Expanded(
            child: TextField(
              controller: _paramControllers[key],
              keyboardType: TextInputType.number,
            ),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Controls',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              numberField('FFT Window', 'nperseg'),
              const SizedBox(height: 6),
              numberField('Overlap', 'noverlap'),
              const SizedBox(height: 6),
              numberField('Fan Value', 'fan'),
              const SizedBox(height: 6),
              numberField('Min Delta t', 'minDt'),
              const SizedBox(height: 6),
              numberField('Max Delta t', 'maxDt'),
              const SizedBox(height: 6),
              numberField('Peak Neighborhood', 'peakNb'),
              const SizedBox(height: 6),
              numberField('Min Occurrence', 'minOcc'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: _singleAnalysis,
                    child: const Text('Single Analysis'),
                  ),
                  FilledButton(
                    onPressed: _batchAnalysis,
                    child: const Text('Batch Analysis'),
                  ),
                  FilledButton(
                    onPressed: _findCommon,
                    child: const Text('Find Common'),
                  ),
                  FilledButton.tonal(
                    onPressed: _clearAll,
                    child: const Text('Clear'),
                  ),
                  FilledButton.tonal(
                    onPressed: _saveReport,
                    child: const Text('Save Report'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpectrogramTab(AnalysisResult? latest) {
    if (latest == null) {
      return const Center(
        child: Text('Run an analysis to render spectrogram data.'),
      );
    }

    return Column(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: SignalPainter(signal: latest.signal),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: SpectrogramPainter(
                  magnitudeDb: latest.magnitudeDb,
                  peaks: latest.peaks,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeaksTab(AnalysisResult? latest) {
    if (latest == null) {
      return const Center(child: Text('No peak data available yet.'));
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: PeakConstellationPainter(
                  peaks: latest.peaks,
                  fanValue: _engine.fanValue,
                  minTimeDelta: _engine.minTimeDelta,
                  maxTimeDelta: _engine.maxTimeDelta,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                _fingerprintPreview(latest.fingerprints),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommonTab() {
    if (_commonFingerprints.isEmpty) {
      return const Center(
        child: Text(
          'Run batch analysis and then Find Common to populate this tab.',
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: SimilarityMatrixPainter(matrix: _similarityMatrix),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                _commonPreview(),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGeometryTab() {
    if (_analyses.isEmpty) {
      return const Center(child: Text('Geometry summary will appear here.'));
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: GeometryPainter(analyses: _analyses),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                _geometryPreview(),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConsoleTab() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: SelectableText(
          _console.toString().isEmpty
              ? 'Console output will appear here.'
              : _console.toString(),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }

  bool _updateEngineParams() {
    try {
      _engine.nperseg = int.parse(_paramControllers['nperseg']!.text.trim());
      _engine.noverlap = int.parse(_paramControllers['noverlap']!.text.trim());
      _engine.fanValue = int.parse(_paramControllers['fan']!.text.trim());
      _engine.minTimeDelta = int.parse(_paramControllers['minDt']!.text.trim());
      _engine.maxTimeDelta = int.parse(_paramControllers['maxDt']!.text.trim());
      _engine.peakNeighborhood = int.parse(
        _paramControllers['peakNb']!.text.trim(),
      );
    } catch (_) {
      _snack('All parameters must be valid integers.');
      return false;
    }
    return true;
  }

  List<String> _parseInput() {
    final lines = _inputController.text.split('\n');
    final list = <String>[];
    for (final line in lines) {
      var cleaned = line.trim().replaceAll('0x', '').replaceAll(' ', '');
      cleaned = cleaned.replaceAll(RegExp('[^0-9a-fA-F]'), '');
      if (cleaned.length >= 4) {
        list.add(cleaned);
      }
    }
    return list;
  }

  Future<void> _singleAnalysis() async {
    if (!_updateEngineParams()) {
      return;
    }

    final hexList = _parseInput();
    if (hexList.isEmpty) {
      _snack('No valid hex payload found.');
      return;
    }

    final hex = hexList.first;
    setState(() {
      _status = 'Analyzing single payload (${hex.length ~/ 2} bytes)...';
    });

    try {
      final result = _engine.fullAnalysis(hex);
      setState(() {
        _analyses = [result];
        _dataLabels = ['Data-1 (${hex.length ~/ 2}B)'];
        _commonFingerprints = [];
        _similarityMatrix = [];
        _status =
            'Single analysis complete: ${result.peaks.length} peaks, ${result.fingerprints.length} fingerprints';
        _tabs.animateTo(0);
      });
      _appendLog('Single analysis done for ${hex.length ~/ 2} bytes.');
    } catch (e) {
      _snack('Analysis failed: $e');
    }
  }

  Future<void> _batchAnalysis() async {
    if (!_updateEngineParams()) {
      return;
    }

    final hexList = _parseInput();
    if (hexList.isEmpty) {
      _snack('No valid hex payload found.');
      return;
    }

    final results = <AnalysisResult>[];
    final labels = <String>[];
    _appendLog('============================================================');
    _appendLog('BATCH ANALYSIS STARTED (${hexList.length} payloads)');
    _appendLog('============================================================');

    for (var i = 0; i < hexList.length; i++) {
      final hex = hexList[i];
      setState(() {
        _status = 'Analyzing ${i + 1}/${hexList.length}...';
      });
      try {
        final result = _engine.fullAnalysis(hex);
        results.add(result);
        labels.add('#${i + 1} (${hex.length ~/ 2}B)');
        _appendLog(
          '  ok ${labels.last}: ${result.peaks.length} peaks, ${result.fingerprints.length} fp',
        );
      } catch (e) {
        _appendLog('  err #${i + 1}: $e');
      }
    }

    setState(() {
      _analyses = results;
      _dataLabels = labels;
      _commonFingerprints = [];
      _similarityMatrix = [];
      _status =
          'Batch analysis complete: ${results.length}/${hexList.length} success';
    });
    _appendLog('Batch complete: ${results.length}/${hexList.length} success.');
  }

  Future<void> _findCommon() async {
    if (_analyses.length < 2) {
      _snack('At least two analyses are required to find common fingerprints.');
      return;
    }

    var minOccurrence = 2;
    try {
      minOccurrence = int.parse(_paramControllers['minOcc']!.text.trim());
    } catch (_) {}

    setState(() {
      _status = 'Searching for common fingerprints...';
    });

    final commonResult = _finder.findCommon(
      _analyses,
      minOccurrences: minOccurrence,
    );
    final similarity = _finder.computeSimilarityMatrix(_analyses);

    setState(() {
      _commonFingerprints = commonResult.commonSorted;
      _similarityMatrix = similarity;
      _status =
          'Common fingerprint analysis complete: ${_commonFingerprints.length} patterns found';
      _tabs.animateTo(2);
    });

    _appendLog('============================================================');
    _appendLog('COMMON FINGERPRINT RESULTS');
    _appendLog('============================================================');
    _appendLog('Total common fingerprints: ${_commonFingerprints.length}');
    _appendLog(
      'Frequency-pair groups: ${commonResult.frequencyPairGroups.length}',
    );
  }

  Future<void> _saveReport() async {
    if (_analyses.isEmpty) {
      _snack('Nothing to export.');
      return;
    }

    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${dir.path}/hash_fingerprint_report_$stamp.txt');

    final sb = StringBuffer();
    sb.writeln('HASH FINGERPRINT ANALYSIS REPORT');
    sb.writeln(
      '======================================================================',
    );
    sb.writeln();
    sb.writeln('Total payloads: ${_analyses.length}');

    for (var i = 0; i < _analyses.length; i++) {
      final result = _analyses[i];
      final label = i < _dataLabels.length ? _dataLabels[i] : '#${i + 1}';
      sb.writeln();
      sb.writeln(
        '------------------------------------------------------------',
      );
      sb.writeln('DATA: $label');
      sb.writeln('Bytes: ${result.hexLength}');
      sb.writeln('Peaks: ${result.peaks.length}');
      sb.writeln('Fingerprints: ${result.fingerprints.length}');
      if (result.geometry != null) {
        final g = result.geometry!;
        sb.writeln('Geometry:');
        sb.writeln(
          '  centroid(freq,time): (${g.centroidFreq.toStringAsFixed(2)}, ${g.centroidTime.toStringAsFixed(2)})',
        );
        sb.writeln(
          '  spread(freq,time): (${g.freqSpread.toStringAsFixed(2)}, ${g.timeSpread.toStringAsFixed(2)})',
        );
        sb.writeln('  average power: ${g.avgPower.toStringAsFixed(2)} dB');
        sb.writeln('  max power: ${g.maxPower.toStringAsFixed(2)} dB');
      }
      sb.writeln('Top fingerprints (first 50):');
      for (final fp in result.fingerprints.take(50)) {
        sb.writeln(
          '  ${fp.hash} | ${fp.raw} | power=${fp.anchorPower.toStringAsFixed(1)} dB',
        );
      }
    }

    if (_analyses.length >= 2) {
      sb.writeln();
      sb.writeln(
        '======================================================================',
      );
      sb.writeln('COMMON FINGERPRINTS: ${_commonFingerprints.length}');
      sb.writeln(
        '======================================================================',
      );
      for (final item in _commonFingerprints.take(100)) {
        final info = item.value;
        sb.writeln(
          '[${info.count}/${_analyses.length}] ${item.key} | ${info.rawPattern} | datasets=${info.dataIndices}',
        );
      }
    }

    await file.writeAsString(sb.toString());
    _appendLog('Report exported: ${file.path}');
    _snack('Report saved to: ${file.path}');
  }

  void _clearAll() {
    setState(() {
      _analyses = [];
      _dataLabels = [];
      _commonFingerprints = [];
      _similarityMatrix = [];
      _console.clear();
      _status = 'Cleared. Ready for new input.';
    });
  }

  void _appendLog(String message) {
    setState(() {
      _console.writeln(message);
    });
  }

  void _snack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _fingerprintPreview(List<FingerprintItem> fps) {
    final sb = StringBuffer();
    sb.writeln('Total fingerprints: ${fps.length}');
    sb.writeln(
      '======================================================================',
    );
    sb.writeln('Hash             | f1   | f2   | dt  | p1 (dB) | p2 (dB)');
    sb.writeln(
      '----------------------------------------------------------------------',
    );
    for (final fp in fps.take(500)) {
      sb.writeln(
        '${fp.hash.padRight(16)} | '
        '${fp.anchorFreq.toString().padLeft(4)} | '
        '${fp.targetFreq.toString().padLeft(4)} | '
        '${fp.timeDelta.toString().padLeft(3)} | '
        '${fp.anchorPower.toStringAsFixed(2).padLeft(7)} | '
        '${fp.targetPower.toStringAsFixed(2).padLeft(7)}',
      );
    }
    return sb.toString();
  }

  String _commonPreview() {
    final sb = StringBuffer();
    sb.writeln('COMMON FINGERPRINTS: ${_commonFingerprints.length}');
    sb.writeln(
      '======================================================================',
    );

    final grouped = <int, List<MapEntry<String, CommonFingerprintInfo>>>{};
    for (final entry in _commonFingerprints) {
      grouped.putIfAbsent(entry.value.count, () => []).add(entry);
    }

    final sortedCounts = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final count in sortedCounts) {
      final items = grouped[count]!;
      final pct = _analyses.isEmpty ? 0 : (count / _analyses.length) * 100;
      sb.writeln();
      sb.writeln(
        '--- $count/${_analyses.length} datasets (${pct.toStringAsFixed(0)}%) - ${items.length} patterns ---',
      );
      for (final item in items.take(30)) {
        final info = item.value;
        sb.writeln(
          '${item.key} | f(${info.freqPair.$1},${info.freqPair.$2}) dt=${info.timeDelta} | '
          'power=${info.avgAnchorPower.toStringAsFixed(1)} dB | data=${info.dataIndices}',
        );
      }
      if (items.length > 30) {
        sb.writeln('... and ${items.length - 30} more');
      }
    }

    return sb.toString();
  }

  String _geometryPreview() {
    final sb = StringBuffer();
    sb.writeln('GEOMETRY SUMMARY - ${_analyses.length} payloads');
    sb.writeln(
      '======================================================================',
    );

    final centroidFreqs = <double>[];
    final centroidTimes = <double>[];
    final spreads = <double>[];
    final peakCounts = <double>[];

    for (var i = 0; i < _analyses.length; i++) {
      final geo = _analyses[i].geometry;
      if (geo == null) {
        continue;
      }
      final label = i < _dataLabels.length ? _dataLabels[i] : '#${i + 1}';
      sb.writeln();
      sb.writeln(label);
      sb.writeln('  peaks: ${geo.numPeaks}');
      sb.writeln(
        '  centroid (f,t): (${geo.centroidFreq.toStringAsFixed(2)}, ${geo.centroidTime.toStringAsFixed(2)})',
      );
      sb.writeln(
        '  spread (f,t): (${geo.freqSpread.toStringAsFixed(2)}, ${geo.timeSpread.toStringAsFixed(2)})',
      );
      sb.writeln('  range freq/time: ${geo.freqRange} / ${geo.timeRange}');
      sb.writeln(
        '  avg/max power: ${geo.avgPower.toStringAsFixed(2)} / ${geo.maxPower.toStringAsFixed(2)} dB',
      );
      sb.writeln('  mean distance: ${geo.meanDistance.toStringAsFixed(2)}');

      centroidFreqs.add(geo.centroidFreq);
      centroidTimes.add(geo.centroidTime);
      spreads.add(geo.freqSpread);
      peakCounts.add(geo.numPeaks.toDouble());
    }

    if (centroidFreqs.length >= 2) {
      sb.writeln();
      sb.writeln(
        '======================================================================',
      );
      sb.writeln('SHARED GEOMETRY');
      sb.writeln(
        '======================================================================',
      );
      sb.writeln(
        'mean centroid freq: ${_mean(centroidFreqs).toStringAsFixed(2)} (sd=${_std(centroidFreqs).toStringAsFixed(2)})',
      );
      sb.writeln(
        'mean centroid time: ${_mean(centroidTimes).toStringAsFixed(2)} (sd=${_std(centroidTimes).toStringAsFixed(2)})',
      );
      sb.writeln(
        'mean freq spread: ${_mean(spreads).toStringAsFixed(2)} (sd=${_std(spreads).toStringAsFixed(2)})',
      );
      sb.writeln(
        'mean peak count: ${_mean(peakCounts).toStringAsFixed(2)} (sd=${_std(peakCounts).toStringAsFixed(2)})',
      );
    }

    return sb.toString();
  }
}

class SpectrogramEngine {
  SpectrogramEngine({
    this.nperseg = 32,
    this.noverlap = 24,
    this.fanValue = 10,
    this.minTimeDelta = 1,
    this.maxTimeDelta = 50,
    this.peakNeighborhood = 15,
  });

  int nperseg;
  int noverlap;
  int fanValue;
  int minTimeDelta;
  int maxTimeDelta;
  int peakNeighborhood;

  AnalysisResult fullAnalysis(String hexStr) {
    final parsed = hexToSignal(hexStr);
    final spectrogram = computeSpectrogram(parsed.signal);
    final peaks = findPeaks2D(spectrogram.magnitudeDb);
    final fingerprints = generateFingerprints(peaks);
    final geometry = computeGeometry(peaks);

    return AnalysisResult(
      signal: parsed.signal,
      rawBytes: parsed.rawBytes,
      frequencies: spectrogram.frequencies,
      times: spectrogram.times,
      magnitude: spectrogram.magnitude,
      magnitudeDb: spectrogram.magnitudeDb,
      peaks: peaks,
      fingerprints: fingerprints,
      geometry: geometry,
      hexLength: parsed.rawBytes.length,
    );
  }

  ({List<double> signal, List<int> rawBytes}) hexToSignal(String hexStr) {
    var cleaned = hexStr
        .trim()
        .replaceAll(' ', '')
        .replaceAll('\n', '')
        .replaceAll('0x', '');
    if (!RegExp('^[0-9a-fA-F]+\$').hasMatch(cleaned)) {
      throw Exception('Invalid hex format.');
    }
    if (cleaned.length.isOdd) {
      cleaned = '0$cleaned';
    }
    final bytes = <int>[];
    for (var i = 0; i < cleaned.length; i += 2) {
      bytes.add(int.parse(cleaned.substring(i, i + 2), radix: 16));
    }
    if (bytes.length < 4) {
      throw Exception('Input is too short. At least 4 bytes are required.');
    }

    final minVal = bytes.reduce(min).toDouble();
    final maxVal = bytes.reduce(max).toDouble();
    final signal = bytes
        .map((v) {
          if (maxVal == minVal) {
            return 0.0;
          }
          return 2.0 * ((v - minVal) / (maxVal - minVal)) - 1.0;
        })
        .toList(growable: false);

    return (signal: signal, rawBytes: bytes);
  }

  SpectrogramData computeSpectrogram(List<double> signal, {double fs = 256.0}) {
    final seg = max(4, min(nperseg, signal.length));
    final overlap = min(noverlap, seg - 1);
    final step = max(1, seg - overlap);
    final bins = (seg ~/ 2) + 1;

    final windows = <List<double>>[];
    for (var start = 0; start + seg <= signal.length; start += step) {
      final frame = signal.sublist(start, start + seg);
      windows.add(_applyHannWindow(frame));
    }
    if (windows.isEmpty) {
      throw Exception('Unable to build STFT windows.');
    }

    final times = <double>[];
    final frequencyBins = List<double>.generate(bins, (k) => k * fs / seg);
    final magnitudeByFrame = <List<double>>[];

    for (var i = 0; i < windows.length; i++) {
      final frame = windows[i];
      magnitudeByFrame.add(_dftMagnitudes(frame));
      times.add(i.toDouble());
    }

    final magnitude = List<List<double>>.generate(
      bins,
      (f) =>
          List<double>.generate(windows.length, (t) => magnitudeByFrame[t][f]),
    );
    final magnitudeDb = magnitude
        .map((row) => row.map((v) => 20.0 * log(v + 1e-10) / ln10).toList())
        .toList();

    return SpectrogramData(
      frequencies: frequencyBins,
      times: times,
      magnitude: magnitude,
      magnitudeDb: magnitudeDb,
    );
  }

  List<ListPeak> findPeaks2D(List<List<double>> magnitudeDb) {
    if (magnitudeDb.isEmpty || magnitudeDb.first.isEmpty) {
      return [];
    }

    final rows = magnitudeDb.length;
    final cols = magnitudeDb.first.length;
    final neighborhood = max(3, min(peakNeighborhood, min(rows, cols) ~/ 2));

    final flat = <double>[];
    for (final row in magnitudeDb) {
      flat.addAll(row);
    }
    final threshold = _median(flat) + (0.5 * _std(flat));
    final detected = List<List<bool>>.generate(
      rows,
      (_) => List<bool>.filled(cols, false),
    );

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final current = magnitudeDb[r][c];
        if (current <= threshold) {
          continue;
        }

        var localMax = current;
        for (
          var rr = max(0, r - neighborhood);
          rr <= min(rows - 1, r + neighborhood);
          rr++
        ) {
          for (
            var cc = max(0, c - neighborhood);
            cc <= min(cols - 1, c + neighborhood);
            cc++
          ) {
            if (magnitudeDb[rr][cc] > localMax) {
              localMax = magnitudeDb[rr][cc];
            }
          }
        }
        if ((current - localMax).abs() < 1e-9) {
          detected[r][c] = true;
        }
      }
    }

    final visited = List<List<bool>>.generate(
      rows,
      (_) => List<bool>.filled(cols, false),
    );
    final peaks = <ListPeak>[];
    const dirs = [
      (-1, -1),
      (-1, 0),
      (-1, 1),
      (0, -1),
      (0, 1),
      (1, -1),
      (1, 0),
      (1, 1),
    ];

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (!detected[r][c] || visited[r][c]) {
          continue;
        }

        final queue = <(int, int)>[(r, c)];
        visited[r][c] = true;
        var bestR = r;
        var bestC = c;
        var bestPower = magnitudeDb[r][c];

        while (queue.isNotEmpty) {
          final current = queue.removeLast();
          final cr = current.$1;
          final cc = current.$2;
          final power = magnitudeDb[cr][cc];
          if (power > bestPower) {
            bestPower = power;
            bestR = cr;
            bestC = cc;
          }

          for (final d in dirs) {
            final nr = cr + d.$1;
            final nc = cc + d.$2;
            if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) {
              continue;
            }
            if (detected[nr][nc] && !visited[nr][nc]) {
              visited[nr][nc] = true;
              queue.add((nr, nc));
            }
          }
        }

        peaks.add(
          ListPeak(freqIndex: bestR, timeIndex: bestC, power: bestPower),
        );
      }
    }

    peaks.sort((a, b) => b.power.compareTo(a.power));
    return peaks;
  }

  List<FingerprintItem> generateFingerprints(List<ListPeak> peaks) {
    final list = <FingerprintItem>[];
    final sorted = [...peaks]
      ..sort((a, b) => a.timeIndex.compareTo(b.timeIndex));

    for (var i = 0; i < sorted.length; i++) {
      final anchor = sorted[i];
      final end = min(sorted.length, i + 1 + fanValue);
      for (var t = i + 1; t < end; t++) {
        final target = sorted[t];
        final dt = target.timeIndex - anchor.timeIndex;
        if (dt < minTimeDelta || dt > maxTimeDelta) {
          continue;
        }

        final raw = '${anchor.freqIndex}|${target.freqIndex}|$dt';
        final hashValue = sha256
            .convert(utf8.encode(raw))
            .toString()
            .substring(0, 16);
        list.add(
          FingerprintItem(
            hash: hashValue,
            raw: raw,
            anchorFreq: anchor.freqIndex,
            targetFreq: target.freqIndex,
            timeDelta: dt,
            anchorTime: anchor.timeIndex,
            anchorPower: anchor.power,
            targetPower: target.power,
          ),
        );
      }
    }

    return list;
  }

  GeometryStats? computeGeometry(List<ListPeak> peaks) {
    if (peaks.length < 2) {
      return null;
    }

    final freqs = peaks.map((e) => e.freqIndex.toDouble()).toList();
    final times = peaks.map((e) => e.timeIndex.toDouble()).toList();
    final powers = peaks.map((e) => e.power).toList();

    final totalPower = powers.fold<double>(0, (sum, v) => sum + v);
    final centroidF = totalPower > 0
        ? _weightedMean(freqs, powers)
        : _mean(freqs);
    final centroidT = totalPower > 0
        ? _weightedMean(times, powers)
        : _mean(times);

    final distances = <double>[];
    for (var i = 0; i < peaks.length; i++) {
      for (var j = i + 1; j < min(i + 5, peaks.length); j++) {
        final df = (peaks[j].freqIndex - peaks[i].freqIndex).toDouble();
        final dt = (peaks[j].timeIndex - peaks[i].timeIndex).toDouble();
        distances.add(sqrt(df * df + dt * dt));
      }
    }

    final top = [...peaks]..sort((a, b) => b.power.compareTo(a.power));
    final profile = top
        .take(10)
        .map((e) => e.freqIndex)
        .toList(growable: false);

    final powerDistribution = _histogram(powers, bins: 8);
    return GeometryStats(
      numPeaks: peaks.length,
      centroidFreq: centroidF,
      centroidTime: centroidT,
      freqSpread: _std(freqs),
      timeSpread: _std(times),
      freqRange: (freqs.reduce(min), freqs.reduce(max)),
      timeRange: (times.reduce(min), times.reduce(max)),
      avgPower: _mean(powers),
      maxPower: powers.reduce(max),
      meanDistance: distances.isEmpty ? 0 : _mean(distances),
      topFreqProfile: profile,
      powerDistribution: powerDistribution,
    );
  }

  List<double> _applyHannWindow(List<double> frame) {
    final n = frame.length;
    if (n <= 1) {
      return frame;
    }
    return List<double>.generate(
      n,
      (i) => frame[i] * (0.5 - 0.5 * cos((2 * pi * i) / (n - 1))),
    );
  }

  List<double> _dftMagnitudes(List<double> frame) {
    final n = frame.length;
    final bins = (n ~/ 2) + 1;
    final mags = List<double>.filled(bins, 0);
    for (var k = 0; k < bins; k++) {
      var re = 0.0;
      var im = 0.0;
      for (var m = 0; m < n; m++) {
        final angle = -2 * pi * k * m / n;
        re += frame[m] * cos(angle);
        im += frame[m] * sin(angle);
      }
      mags[k] = sqrt(re * re + im * im);
    }
    return mags;
  }
}

class CommonFingerprintFinder {
  CommonResult findCommon(
    List<AnalysisResult> analyses, {
    int minOccurrences = 2,
  }) {
    final fpMap = <String, List<(int, FingerprintItem)>>{};

    for (var i = 0; i < analyses.length; i++) {
      final seen = <String>{};
      for (final fp in analyses[i].fingerprints) {
        if (seen.contains(fp.hash)) {
          continue;
        }
        fpMap.putIfAbsent(fp.hash, () => []).add((i, fp));
        seen.add(fp.hash);
      }
    }

    final common = <String, CommonFingerprintInfo>{};
    fpMap.forEach((hash, occurrences) {
      if (occurrences.length < minOccurrences) {
        return;
      }
      final first = occurrences.first.$2;
      common[hash] = CommonFingerprintInfo(
        count: occurrences.length,
        rawPattern: first.raw,
        dataIndices: occurrences.map((o) => o.$1).toList(),
        avgAnchorPower: _mean(
          occurrences.map((o) => o.$2.anchorPower).toList(),
        ),
        avgTargetPower: _mean(
          occurrences.map((o) => o.$2.targetPower).toList(),
        ),
        freqPair: (first.anchorFreq, first.targetFreq),
        timeDelta: first.timeDelta,
      );
    });

    final groups =
        <(int, int), List<MapEntry<String, CommonFingerprintInfo>>>{};
    common.forEach((h, info) {
      groups.putIfAbsent(info.freqPair, () => []).add(MapEntry(h, info));
    });

    final sorted = common.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.count.compareTo(a.value.count);
        if (byCount != 0) {
          return byCount;
        }
        return b.value.avgAnchorPower.compareTo(a.value.avgAnchorPower);
      });

    return CommonResult(commonSorted: sorted, frequencyPairGroups: groups);
  }

  List<List<double>> computeSimilarityMatrix(List<AnalysisResult> analyses) {
    final n = analyses.length;
    final matrix = List<List<double>>.generate(
      n,
      (_) => List<double>.filled(n, 0),
    );
    final sets = analyses
        .map((a) => a.fingerprints.map((f) => f.hash).toSet())
        .toList(growable: false);

    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        if (i == j) {
          matrix[i][j] = 1.0;
          continue;
        }
        if (sets[i].isEmpty || sets[j].isEmpty) {
          continue;
        }
        final intersection = sets[i].intersection(sets[j]).length;
        final union = sets[i].union(sets[j]).length;
        matrix[i][j] = union == 0 ? 0 : intersection / union;
      }
    }
    return matrix;
  }
}

class SpectrogramData {
  SpectrogramData({
    required this.frequencies,
    required this.times,
    required this.magnitude,
    required this.magnitudeDb,
  });

  final List<double> frequencies;
  final List<double> times;
  final List<List<double>> magnitude;
  final List<List<double>> magnitudeDb;
}

class AnalysisResult {
  AnalysisResult({
    required this.signal,
    required this.rawBytes,
    required this.frequencies,
    required this.times,
    required this.magnitude,
    required this.magnitudeDb,
    required this.peaks,
    required this.fingerprints,
    required this.geometry,
    required this.hexLength,
  });

  final List<double> signal;
  final List<int> rawBytes;
  final List<double> frequencies;
  final List<double> times;
  final List<List<double>> magnitude;
  final List<List<double>> magnitudeDb;
  final List<ListPeak> peaks;
  final List<FingerprintItem> fingerprints;
  final GeometryStats? geometry;
  final int hexLength;
}

class ListPeak {
  ListPeak({
    required this.freqIndex,
    required this.timeIndex,
    required this.power,
  });

  final int freqIndex;
  final int timeIndex;
  final double power;
}

class FingerprintItem {
  FingerprintItem({
    required this.hash,
    required this.raw,
    required this.anchorFreq,
    required this.targetFreq,
    required this.timeDelta,
    required this.anchorTime,
    required this.anchorPower,
    required this.targetPower,
  });

  final String hash;
  final String raw;
  final int anchorFreq;
  final int targetFreq;
  final int timeDelta;
  final int anchorTime;
  final double anchorPower;
  final double targetPower;
}

class GeometryStats {
  GeometryStats({
    required this.numPeaks,
    required this.centroidFreq,
    required this.centroidTime,
    required this.freqSpread,
    required this.timeSpread,
    required this.freqRange,
    required this.timeRange,
    required this.avgPower,
    required this.maxPower,
    required this.meanDistance,
    required this.topFreqProfile,
    required this.powerDistribution,
  });

  final int numPeaks;
  final double centroidFreq;
  final double centroidTime;
  final double freqSpread;
  final double timeSpread;
  final (double, double) freqRange;
  final (double, double) timeRange;
  final double avgPower;
  final double maxPower;
  final double meanDistance;
  final List<int> topFreqProfile;
  final List<int> powerDistribution;
}

class CommonFingerprintInfo {
  CommonFingerprintInfo({
    required this.count,
    required this.rawPattern,
    required this.dataIndices,
    required this.avgAnchorPower,
    required this.avgTargetPower,
    required this.freqPair,
    required this.timeDelta,
  });

  final int count;
  final String rawPattern;
  final List<int> dataIndices;
  final double avgAnchorPower;
  final double avgTargetPower;
  final (int, int) freqPair;
  final int timeDelta;
}

class CommonResult {
  CommonResult({required this.commonSorted, required this.frequencyPairGroups});

  final List<MapEntry<String, CommonFingerprintInfo>> commonSorted;
  final Map<(int, int), List<MapEntry<String, CommonFingerprintInfo>>>
  frequencyPairGroups;
}

class SignalPainter extends CustomPainter {
  SignalPainter({required this.signal});

  final List<double> signal;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF0E1530);
    canvas.drawRect(Offset.zero & size, bg);

    if (signal.isEmpty) {
      return;
    }

    final path = Path();
    for (var i = 0; i < signal.length; i++) {
      final x = (i / max(1, signal.length - 1)) * size.width;
      final y = size.height / 2 - (signal[i] * size.height * 0.42);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF4A9EFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant SignalPainter oldDelegate) {
    return oldDelegate.signal != signal;
  }
}

class SpectrogramPainter extends CustomPainter {
  SpectrogramPainter({required this.magnitudeDb, required this.peaks});

  final List<List<double>> magnitudeDb;
  final List<ListPeak> peaks;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E1530),
    );
    if (magnitudeDb.isEmpty || magnitudeDb.first.isEmpty) {
      return;
    }

    final rows = magnitudeDb.length;
    final cols = magnitudeDb.first.length;
    final values = magnitudeDb.expand((row) => row);
    final minV = values.reduce(min);
    final maxV = values.reduce(max);

    final cellW = size.width / cols;
    final cellH = size.height / rows;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final t = (magnitudeDb[r][c] - minV) / max(1e-9, (maxV - minV));
        final color = Color.lerp(
          const Color(0xFF111933),
          const Color(0xFFFF8A3D),
          t.clamp(0, 1),
        )!;
        canvas.drawRect(
          Rect.fromLTWH(
            c * cellW,
            size.height - (r + 1) * cellH,
            cellW + 0.5,
            cellH + 0.5,
          ),
          Paint()..color = color,
        );
      }
    }

    final peakPaint = Paint()..color = const Color(0xFF4CF4D7);
    for (final p in peaks) {
      final x = (p.timeIndex / max(1, cols - 1)) * size.width;
      final y = size.height - (p.freqIndex / max(1, rows - 1)) * size.height;
      canvas.drawCircle(Offset(x, y), 1.6, peakPaint);
    }
  }

  @override
  bool shouldRepaint(covariant SpectrogramPainter oldDelegate) {
    return oldDelegate.magnitudeDb != magnitudeDb || oldDelegate.peaks != peaks;
  }
}

class PeakConstellationPainter extends CustomPainter {
  PeakConstellationPainter({
    required this.peaks,
    required this.fanValue,
    required this.minTimeDelta,
    required this.maxTimeDelta,
  });

  final List<ListPeak> peaks;
  final int fanValue;
  final int minTimeDelta;
  final int maxTimeDelta;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E1530),
    );
    if (peaks.isEmpty) {
      return;
    }

    final maxTime = peaks.map((p) => p.timeIndex).reduce(max).toDouble();
    final maxFreq = peaks.map((p) => p.freqIndex).reduce(max).toDouble();
    final sorted = [...peaks]
      ..sort((a, b) => a.timeIndex.compareTo(b.timeIndex));

    final linePaint = Paint()
      ..color = const Color(0xFFFF6E62).withValues(alpha: 0.30)
      ..strokeWidth = 0.7;
    var drawn = 0;
    for (var i = 0; i < sorted.length; i++) {
      final anchor = sorted[i];
      final end = min(sorted.length, i + 1 + fanValue);
      for (var t = i + 1; t < end; t++) {
        final target = sorted[t];
        final dt = target.timeIndex - anchor.timeIndex;
        if (dt < minTimeDelta || dt > maxTimeDelta) {
          continue;
        }

        final a = Offset(
          (anchor.timeIndex / max(1, maxTime)) * size.width,
          size.height - (anchor.freqIndex / max(1, maxFreq)) * size.height,
        );
        final b = Offset(
          (target.timeIndex / max(1, maxTime)) * size.width,
          size.height - (target.freqIndex / max(1, maxFreq)) * size.height,
        );
        canvas.drawLine(a, b, linePaint);
        drawn++;
        if (drawn > 220) {
          break;
        }
      }
      if (drawn > 220) {
        break;
      }
    }

    final pointPaint = Paint()..color = const Color(0xFF57B7FF);
    for (final p in peaks) {
      final x = (p.timeIndex / max(1, maxTime)) * size.width;
      final y = size.height - (p.freqIndex / max(1, maxFreq)) * size.height;
      canvas.drawCircle(Offset(x, y), 2.0, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant PeakConstellationPainter oldDelegate) {
    return oldDelegate.peaks != peaks;
  }
}

class SimilarityMatrixPainter extends CustomPainter {
  SimilarityMatrixPainter({required this.matrix});

  final List<List<double>> matrix;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E1530),
    );
    if (matrix.isEmpty || matrix.first.isEmpty) {
      return;
    }

    final n = matrix.length;
    final cellW = size.width / n;
    final cellH = size.height / n;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final v = matrix[r][c].clamp(0, 1).toDouble();
        final color = Color.lerp(
          const Color(0xFF1B2244),
          const Color(0xFF25C2A0),
          v,
        )!;
        canvas.drawRect(
          Rect.fromLTWH(c * cellW, r * cellH, cellW - 1, cellH - 1),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SimilarityMatrixPainter oldDelegate) {
    return oldDelegate.matrix != matrix;
  }
}

class GeometryPainter extends CustomPainter {
  GeometryPainter({required this.analyses});

  final List<AnalysisResult> analyses;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E1530),
    );

    final geos = analyses
        .map((a) => a.geometry)
        .whereType<GeometryStats>()
        .toList();
    if (geos.isEmpty) {
      return;
    }

    final maxTime = geos.map((g) => g.centroidTime).reduce(max);
    final maxFreq = geos.map((g) => g.centroidFreq).reduce(max);
    final maxPeaks = geos.map((g) => g.numPeaks).reduce(max).toDouble();

    for (final g in geos) {
      final x = (g.centroidTime / max(1e-9, maxTime)) * size.width;
      final y =
          size.height - (g.centroidFreq / max(1e-9, maxFreq)) * size.height;
      final radius = 4 + (g.numPeaks / max(1e-9, maxPeaks)) * 12;
      final fill = Paint()
        ..color = const Color(0xFF4A9EFF).withValues(alpha: 0.7);
      canvas.drawCircle(Offset(x, y), radius, fill);
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant GeometryPainter oldDelegate) {
    return oldDelegate.analyses != analyses;
  }
}

double _mean(List<double> values) {
  if (values.isEmpty) {
    return 0;
  }
  return values.reduce((a, b) => a + b) / values.length;
}

double _std(List<double> values) {
  if (values.length <= 1) {
    return 0;
  }
  final m = _mean(values);
  final variance =
      values
          .map((v) {
            final d = v - m;
            return d * d;
          })
          .reduce((a, b) => a + b) /
      values.length;
  return sqrt(variance);
}

double _median(List<double> values) {
  if (values.isEmpty) {
    return 0;
  }
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) {
    return sorted[mid];
  }
  return (sorted[mid - 1] + sorted[mid]) / 2;
}

double _weightedMean(List<double> values, List<double> weights) {
  if (values.isEmpty || values.length != weights.length) {
    return 0;
  }
  final totalWeight = weights.fold<double>(0, (sum, w) => sum + w);
  if (totalWeight == 0) {
    return _mean(values);
  }
  var weighted = 0.0;
  for (var i = 0; i < values.length; i++) {
    weighted += values[i] * weights[i];
  }
  return weighted / totalWeight;
}

List<int> _histogram(List<double> values, {required int bins}) {
  if (values.isEmpty || bins <= 0) {
    return List<int>.filled(max(0, bins), 0);
  }

  final minV = values.reduce(min);
  final maxV = values.reduce(max);
  if ((maxV - minV).abs() < 1e-12) {
    final out = List<int>.filled(bins, 0);
    out[bins ~/ 2] = values.length;
    return out;
  }

  final hist = List<int>.filled(bins, 0);
  final width = (maxV - minV) / bins;
  for (final v in values) {
    var idx = ((v - minV) / width).floor();
    idx = idx.clamp(0, bins - 1);
    hist[idx] += 1;
  }
  return hist;
}
