import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class TwoLevelScreen extends StatefulWidget {
  const TwoLevelScreen({super.key});

  @override
  State<TwoLevelScreen> createState() => _TwoLevelScreenState();
}

class _TwoLevelScreenState extends State<TwoLevelScreen> {
  final RefreshController _controller = RefreshController();
  bool _isSecondFloorOpen = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TwoLevel (Second Floor)'),
        actions: [
          if (_isSecondFloorOpen)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.twoLevelComplete();
              },
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshConfiguration(
          twiceTriggerDistance: 130.0,
          closeTwoLevelDistance: 60.0,
          child: SmartScroll(
            controller: _controller,
            enablePullDown: true,
            enableTwoLevel: true,
            header: TwoLevelHeader(
              displayAlignment: TwoLevelDisplayAlignment.fromTop,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              twoLevelWidget: Container(
                color: const Color(0xFF0F172A),
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.rocket_launch,
                                size: 72, color: Colors.amber),
                            const SizedBox(height: 16),
                            const Text(
                              'Second Floor Unlocked',
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'You revealed the full-screen second floor!\nSwipe up or tap the button below to return.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 14),
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber,
                                foregroundColor: Colors.black87,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 12),
                              ),
                              icon: const Icon(Icons.arrow_upward),
                              label: const Text('Return to First Floor',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                              onPressed: () {
                                _controller.twoLevelComplete();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            onRefresh: () async {
              await Future.delayed(const Duration(milliseconds: 1000));
              _controller.refreshCompleted();
            },
            onTwoLevel: (isOpen) {
              setState(() {
                _isSecondFloorOpen = isOpen;
              });
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: Colors.indigo.shade50,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.swipe_down, color: Colors.indigo, size: 32),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pull down deep to enter the Second Floor!',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.indigo),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Pull past 130px to automatically reveal the full-screen Second Floor.',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ...List.generate(
                  15,
                  (i) => Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text('First Floor Item #${i + 1}'),
                      subtitle:
                          const Text('Pull down deeply from the top edge'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
