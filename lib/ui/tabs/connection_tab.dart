import 'package:material_ui/material_ui.dart';

import '../../models/yolobox_models.dart';
import '../../protocol/yolobox_constants.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class ConnectionTab extends StatefulWidget {
  final YoloBoxController controller;

  const ConnectionTab({super.key, required this.controller});

  @override
  State<ConnectionTab> createState() => _ConnectionTabState();
}

class _ConnectionTabState extends State<ConnectionTab> {
  late final TextEditingController _hostCtrl;
  late final TextEditingController _controlPortCtrl;
  late final TextEditingController _webPortCtrl;
  late final TextEditingController _httpPortCtrl;
  late final TextEditingController _relayHostIpCtrl;
  late final TextEditingController _relayPortCtrl;

  @override
  void initState() {
    super.initState();
    _hostCtrl = TextEditingController(
      text: widget.controller.host.contains('Demo')
          ? ''
          : widget.controller.host,
    );
    _controlPortCtrl = TextEditingController(
      text: '${widget.controller.controlPort}',
    );
    _webPortCtrl = TextEditingController(
      text: '${widget.controller.webControlPort}',
    );
    _httpPortCtrl = TextEditingController(
      text: '${widget.controller.httpPort}',
    );
    _relayHostIpCtrl = TextEditingController(
      text: widget.controller.relayClientHost,
    );
    _relayPortCtrl = TextEditingController(
      text: '${widget.controller.relayHostPort}',
    );
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _controlPortCtrl.dispose();
    _webPortCtrl.dispose();
    _httpPortCtrl.dispose();
    _relayHostIpCtrl.dispose();
    _relayPortCtrl.dispose();
    super.dispose();
  }

  void _connectManual() {
    final host = _hostCtrl.text.trim();
    if (host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan IP Address YoloBox Ultra')),
      );
      return;
    }
    final cPort = int.tryParse(_controlPortCtrl.text.trim()) ?? YoloBoxPorts.controlWs;
    final wPort = int.tryParse(_webPortCtrl.text.trim()) ?? YoloBoxPorts.webControlWs;
    final hPort = int.tryParse(_httpPortCtrl.text.trim()) ?? YoloBoxPorts.webControlHttp;

    widget.controller.connectToDevice(
      host: host,
      controlPort: cPort,
      webControlPort: wPort,
      httpPort: hPort,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // 1. LAN Auto-Discovery & Demo Mode
        StudioCard(
          borderColor: BroadcastColors.accentCyan.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                icon: Icons.radar_rounded,
                title: 'LAN Auto-Discovery (Wi-Fi Sama)',
                subtitle: ctrl.localWifiIp != null
                    ? 'IP Android Anda: ${ctrl.localWifiIp}'
                    : 'Pastikan HP & YoloBox Ultra berada di jaringan Wi-Fi / router yang sama',
                iconColor: BroadcastColors.accentCyan,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: BroadcastColors.accentCyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: ctrl.isScanning ? null : ctrl.scanLocalNetwork,
                      icon: ctrl.isScanning
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Icon(Icons.wifi_find_rounded),
                      label: Text(
                        ctrl.isScanning
                            ? 'Scanning ${(ctrl.scanProgress * 100).round()}%'
                            : 'Scan Jaringan LAN',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ctrl.isDemoMode
                          ? BroadcastColors.warningAmber
                          : BroadcastColors.textPrimary,
                      side: BorderSide(
                        color: ctrl.isDemoMode
                            ? BroadcastColors.warningAmber
                            : BroadcastColors.border,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                    ),
                    onPressed: () {
                      if (ctrl.isDemoMode) {
                        ctrl.disconnect();
                      } else {
                        ctrl.enterDemoMode();
                      }
                    },
                    icon: Icon(
                      ctrl.isDemoMode
                          ? Icons.stop_circle_outlined
                          : Icons.play_lesson_rounded,
                      size: 18,
                    ),
                    label: Text(ctrl.isDemoMode ? 'Exit Demo' : 'Demo Mode'),
                  ),
                ],
              ),
              if (ctrl.isScanning) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: ctrl.scanProgress,
                  backgroundColor: BroadcastColors.bg,
                  color: BroadcastColors.accentCyan,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
              if (ctrl.discoveredDevices.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Perangkat Ditemukan:',
                  style: TextStyle(
                    color: BroadcastColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final dev in ctrl.discoveredDevices)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: BroadcastColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: BroadcastColors.tallyMulti.withValues(alpha: 0.45),
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.router_rounded,
                        color: BroadcastColors.tallyMulti,
                      ),
                      title: Text(
                        dev.ip,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: BroadcastColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Control 8889: ${dev.hasControlPort ? 'OK' : '-'}  ·  Web 8887: ${dev.hasWebControlPort ? 'OK' : '-'}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: BroadcastColors.textSecondary,
                        ),
                      ),
                      trailing: FilledButton(
                        onPressed: () {
                          _hostCtrl.text = dev.ip;
                          ctrl.connectToDevice(host: dev.ip);
                        },
                        child: const Text('Connect'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Manual IP & Ports Configuration
        StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                icon: Icons.lan_rounded,
                title: 'Koneksi Manual IP Address',
                subtitle: 'Lihat IP di YoloBox Ultra → Settings → Network / Web Control',
                iconColor: BroadcastColors.tallyPreview,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hostCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'YoloBox Ultra IP Address',
                  hintText: 'Contoh: 192.168.1.105',
                  prefixIcon: Icon(Icons.dns_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controlPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Control WS',
                        hintText: '8889',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _webPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Web Control',
                        hintText: '8887',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _httpPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'HTTP Thumb',
                        hintText: '8080',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: BroadcastColors.tallyMulti,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _connectManual,
                      icon: const Icon(Icons.link_rounded),
                      label: const Text(
                        'Connect YoloBox',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  if (ctrl.connectionStatus != ConnectionStatus.disconnected) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BroadcastColors.tallyProgram,
                        side: const BorderSide(color: BroadcastColors.tallyProgram),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onPressed: ctrl.disconnect,
                      icon: const Icon(Icons.link_off_rounded, size: 18),
                      label: const Text('Disconnect'),
                    ),
                  ],
                ],
              ),
              if (ctrl.savedDevices.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Riwayat Perangkat Tersimpan:',
                  style: TextStyle(
                    color: BroadcastColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final saved in ctrl.savedDevices)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: const Icon(
                      Icons.history_rounded,
                      size: 18,
                      color: BroadcastColors.textMuted,
                    ),
                    title: Text(
                      saved.host,
                      style: const TextStyle(
                        color: BroadcastColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      'Ports ${saved.controlPort} / ${saved.webControlPort}',
                      style: const TextStyle(
                        color: BroadcastColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () {
                            _hostCtrl.text = saved.host;
                            ctrl.connectToDevice(
                              host: saved.host,
                              controlPort: saved.controlPort,
                              webControlPort: saved.webControlPort,
                              httpPort: saved.httpPort,
                            );
                          },
                          child: const Text('Connect'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          color: BroadcastColors.textMuted,
                          onPressed: () => ctrl.removeSavedDevice(saved.host),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2.5 Multi-HP Collaboration (2+ HP kontrol 1 YoloBox Ultra bersamaan)
        StudioCard(
          borderColor: BroadcastColors.purpleAccent.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                icon: Icons.devices_rounded,
                title: 'Multi-HP Control (2+ HP Bersamaan)',
                subtitle:
                    'HP 1 sebagai Host ke YoloBox, HP 2/3 gabung ke IP HP 1 tanpa saling tendang sesi',
                iconColor: BroadcastColors.purpleAccent,
              ),
              const SizedBox(height: 12),
              // Host Server Block (HP 1)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BroadcastColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: ctrl.isRelayHostRunning
                        ? BroadcastColors.tallyMulti.withValues(alpha: 0.6)
                        : BroadcastColors.borderSubtle,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'HP 1 — Mode Host Server',
                                style: TextStyle(
                                  color: BroadcastColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                ctrl.isRelayHostRunning
                                    ? 'Aktif di ${ctrl.localWifiIp ?? 'Wi-Fi IP'}:${ctrl.relayHostPort} · ${ctrl.relayConnectedClients} HP Client terhubung'
                                    : 'Aktifkan di HP yang sudah connect ke YoloBox Ultra',
                                style: TextStyle(
                                  color: ctrl.isRelayHostRunning
                                      ? BroadcastColors.tallyMulti
                                      : BroadcastColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ctrl.isRelayHostRunning
                                ? BroadcastColors.tallyProgram
                                : BroadcastColors.purpleAccent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            if (ctrl.isRelayHostRunning) {
                              ctrl.stopRelayHost();
                            } else {
                              final p = int.tryParse(_relayPortCtrl.text.trim()) ?? 8990;
                              ctrl.startRelayHost(port: p);
                            }
                          },
                          child: Text(
                            ctrl.isRelayHostRunning ? 'Stop Host' : 'Start Host',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Client Join Block (HP 2 / HP 3)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'HP 2 / Tablet — Gabung sebagai Client ke HP 1:',
                      style: TextStyle(
                        color: BroadcastColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 28),
                    ),
                    onPressed: ctrl.isScanning
                        ? null
                        : () => ctrl.scanLocalNetwork(autoConnect: true),
                    icon: const Icon(Icons.radar_rounded, size: 15),
                    label: const Text(
                      'Auto Scan Host',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              if (ctrl.discoveredRelayHosts.isNotEmpty) ...[
                const SizedBox(height: 4),
                for (final relayHost in ctrl.discoveredRelayHosts)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: BroadcastColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: BroadcastColors.accentCyan.withValues(alpha: 0.5),
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.smartphone_rounded,
                        color: BroadcastColors.accentCyan,
                      ),
                      title: Text(
                        'HP Host: ${relayHost.ip}:${relayHost.port}',
                        style: const TextStyle(
                          color: BroadcastColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'YoloBox: ${relayHost.yoloboxIp?.isNotEmpty == true ? relayHost.yoloboxIp : '-'} · ${relayHost.connectedClients} Client',
                        style: const TextStyle(
                          color: BroadcastColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      trailing: FilledButton(
                        onPressed: () {
                          _relayHostIpCtrl.text = relayHost.ip;
                          _relayPortCtrl.text = '${relayHost.port}';
                          ctrl.connectRelayClient(
                            relayHost.ip,
                            port: relayHost.port,
                          );
                        },
                        child: const Text('Gabung'),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _relayHostIpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'IP HP 1 (Host)',
                        hintText: ctrl.discoveredRelayHosts.isNotEmpty
                            ? ctrl.discoveredRelayHosts.first.ip
                            : 'Auto-scan atau ketik IP HP 1',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _relayPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Port',
                        hintText: '8990',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ctrl.isRelayClientConnected
                            ? BroadcastColors.tallyProgram
                            : BroadcastColors.accentCyan,
                        foregroundColor: ctrl.isRelayClientConnected
                            ? Colors.white
                            : Colors.black,
                      ),
                      onPressed: () {
                        if (ctrl.isRelayClientConnected) {
                          ctrl.disconnectRelayClient();
                        } else {
                          var ip = _relayHostIpCtrl.text.trim();
                          if (ip.isEmpty && ctrl.discoveredRelayHosts.isNotEmpty) {
                            ip = ctrl.discoveredRelayHosts.first.ip;
                            _relayHostIpCtrl.text = ip;
                          }
                          if (ip.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Tap Auto Scan Host atau masukkan IP HP 1'),
                              ),
                            );
                            return;
                          }
                          final p = int.tryParse(_relayPortCtrl.text.trim()) ?? 8990;
                          ctrl.connectRelayClient(ip, port: p);
                        }
                      },
                      icon: Icon(
                        ctrl.isRelayClientConnected
                            ? Icons.link_off_rounded
                            : Icons.group_add_rounded,
                        size: 18,
                      ),
                      label: Text(
                        ctrl.isRelayClientConnected
                            ? 'Putuskan Client'
                            : 'Gabung ke HP 1 (Host)',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Device Health & Telemetry Dashboard
        StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                icon: Icons.monitor_heart_rounded,
                title: 'Device Telemetry & Info',
                subtitle: ctrl.telemetry.deviceName,
                iconColor: BroadcastColors.tallyMulti,
                trailing: IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  onPressed: ctrl.refreshWebControlData,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoTile('Battery', ctrl.telemetry.battery),
                  _InfoTile('Bitrate', ctrl.telemetry.bitrate),
                  _InfoTile('FPS', ctrl.telemetry.fps),
                  _InfoTile('CPU', ctrl.telemetry.cpu),
                  _InfoTile('Memory', ctrl.telemetry.memory),
                  _InfoTile('Temp', ctrl.telemetry.temperature),
                  _InfoTile('Uptime', ctrl.telemetry.uptime),
                  _InfoTile('Firmware', ctrl.telemetry.firmwareVersion),
                  _InfoTile('Software', ctrl.telemetry.softwareVersion),
                  _InfoTile('Wi-Fi', ctrl.telemetry.wifiSsid),
                  _InfoTile('IPv4', ctrl.telemetry.wifiIpv4),
                  _InfoTile('Serial', ctrl.telemetry.serialNumber),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Live Protocol Activity Console
        StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                icon: Icons.terminal_rounded,
                title: 'Protocol Activity Log',
                subtitle: 'Monitor real-time WebSocket command & response',
                iconColor: BroadcastColors.textSecondary,
                trailing: TextButton(
                  onPressed: ctrl.clearLogs,
                  child: const Text('Clear'),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 170,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BroadcastColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BroadcastColors.borderSubtle),
                ),
                child: ctrl.logs.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada log aktivitas.',
                          style: TextStyle(
                            color: BroadcastColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: ctrl.logs.length,
                        itemBuilder: (context, index) {
                          final entry = ctrl.logs[index];
                          final t =
                              '${entry.timestamp.hour.toString().padLeft(2, '0')}:${entry.timestamp.minute.toString().padLeft(2, '0')}:${entry.timestamp.second.toString().padLeft(2, '0')}';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '[$t] [${entry.source}] ${entry.message}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: entry.isError
                                    ? BroadcastColors.tallyProgram
                                    : BroadcastColors.textSecondary,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: BroadcastColors.bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: BroadcastColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: BroadcastColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: BroadcastColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
