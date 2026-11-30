import 'package:bluey/bluey.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/di/service_locator.dart';
import '../../../shared/domain/recovery_notifier.dart';
import '../domain/scan_sharing_repository.dart';
import 'scan_sharing_cubit.dart';
import 'scan_sharing_state.dart';

/// Two scanners and a peer search on one screen, to check on a phone that
/// they share the radio: each lane keeps counting while the other stops, and
/// finding peers leaves both running.
class ScanSharingScreen extends StatelessWidget {
  const ScanSharingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: getIt<RecoveryNotifier>(),
      builder:
          (context, tick, _) => BlocProvider(
            key: ValueKey('scan-sharing-$tick'),
            create: (_) => ScanSharingCubit(getIt<ScanSharingRepository>()),
            child: const _ScanSharingView(),
          ),
    );
  }
}

class _ScanSharingView extends StatelessWidget {
  const _ScanSharingView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan sharing')),
      body: BlocBuilder<ScanSharingCubit, ScanSharingState>(
        builder:
            (context, state) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                _LaneCard(
                  lane: Lane.everything,
                  title: 'Scanner A: every device',
                  state: state.lane(Lane.everything),
                ),
                _LaneCard(
                  lane: Lane.blueyServers,
                  title: 'Scanner B: Bluey servers only',
                  state: state.lane(Lane.blueyServers),
                ),
                _PeersCard(search: state.peers),
              ],
            ),
      ),
    );
  }
}

class _LaneCard extends StatelessWidget {
  const _LaneCard({
    required this.lane,
    required this.title,
    required this.state,
  });

  final Lane lane;
  final String title;
  final LaneState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ScanSharingCubit>();
    final error = state.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('State: ${state.scanState.name}'),
            Text('Results heard: ${state.results}'),
            Text('Devices: ${state.devices.length}'),
            if (error != null)
              Text(
                'Scan error: $error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed:
                  state.isRunning
                      ? () => cubit.stop(lane)
                      : () => cubit.start(lane),
              child: Text(state.isRunning ? 'Stop' : 'Start'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeersCard extends StatelessWidget {
  const _PeersCard({required this.search});

  final PeerSearch search;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ScanSharingCubit>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bluey peers', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(_wordsFor(search)),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: search is Searching ? null : cubit.findPeers,
              child: const Text('Find peers'),
            ),
          ],
        ),
      ),
    );
  }

  String _wordsFor(PeerSearch search) => switch (search) {
    NotSearched() => 'Not searched yet.',
    Searching() => 'Searching for 5 seconds...',
    PeersFound(peers: []) => 'No peers found.',
    PeersFound(:final peers) =>
      'Found ${peers.length}: ${peers.map(_shortId).join(', ')}',
    SearchFailed(:final message) => 'Search failed: $message',
  };

  String _shortId(ServerId id) => id.value.substring(0, 8);
}
