import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../system/system_channel.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/legal_notice.dart';
import 'update_dialog.dart';

/// Versión instalada (la de pubspec.yaml, leída de Android).
final _version = SystemChannel.appVersion();

const facebookUrl = 'https://facebook.com/codigodan';

/// Donación voluntaria: Ko-fi y llave Bre-B. La app es y seguirá siendo gratis.
void _showDonate(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Invítame un café ☕', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'DR Music Free es y seguirá siendo gratis, sin anuncios y sin funciones de pago. '
                'Si te gusta y quieres apoyar su desarrollo, puedes invitarme un café. Es totalmente voluntario.',
                style: TextStyle(color: AppColors.textDim, height: 1.4),
              ),
              const SizedBox(height: 16),
              if (koFiUrl != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(LucideIcons.coffee, size: 18),
                    label: const Text('Apoyar en Ko-fi'),
                    onPressed: () => launchUrl(Uri.parse(koFiUrl!), mode: LaunchMode.externalApplication),
                  ),
                ),
              if (breBKey != null) ...[
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(LucideIcons.key),
                  title: const Text('Llave Bre-B (Colombia)'),
                  subtitle: SelectableText(breBKey!,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accent)),
                  trailing: IconButton(
                    tooltip: 'Copiar llave',
                    icon: const Icon(LucideIcons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: breBKey!));
                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Llave copiada')));
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Acerca de')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Row(
            children: [
              const AppLogo(),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(appName, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  FutureBuilder<String>(
                    future: _version,
                    builder: (_, s) =>
                        Text('Versión ${s.data ?? '…'} · Android', style: const TextStyle(color: AppColors.textDim)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Hecho con ❤️ por Código Dan · Proyecto personal, gratuito y de código abierto',
            style: TextStyle(fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              const CheckUpdatesButton(),
              if (donationsEnabled)
                OutlinedButton.icon(
                  icon: const Text('☕'),
                  label: const Text('Invítame un café'),
                  onPressed: () => _showDonate(context),
                ),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.code, size: 18),
                label: Text(repoUrl == null ? 'Código en GitHub (próximamente)' : 'Código en GitHub'),
                onPressed: repoUrl == null ? null : () => _open(repoUrl!),
              ),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.externalLink, size: 18),
                label: const Text('facebook.com/codigodan'),
                onPressed: () => _open(facebookUrl),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Aviso legal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          const LegalNotice(),
          const SizedBox(height: 16),
          const Text('Licencia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            '© 2026 Código Dan. Software libre bajo la licencia GNU GPL-3.0: puedes usarlo, '
            'estudiarlo, modificarlo y compartirlo, siempre que las versiones que distribuyas sigan siendo '
            'GPL-3.0 e incluyan su código fuente.\n\n'
            'Usa yt-dlp (Unlicense) mediante youtubedl-android (GPL-3.0), con Python y QuickJS.',
            style: TextStyle(color: AppColors.textDim, height: 1.45),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(LucideIcons.scrollText, size: 18),
              label: const Text('Licencias de las librerías'),
              onPressed: () async {
                final v = await _version;
                if (!context.mounted) return;
                showLicensePage(
                context: context,
                applicationName: appName,
                applicationVersion: v,
                applicationLegalese: '© 2026 Código Dan · GPL-3.0',
              );
              },
            ),
          ),
        ],
      ),
    );
  }
}
