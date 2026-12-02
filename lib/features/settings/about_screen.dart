import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../widgets/legal_notice.dart';

const appName = 'DR Music Free';
const appVersion = '1.0.0';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Acerca de')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: AppColors.logoGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(LucideIcons.music, color: Colors.white, size: 34),
              ),
              const SizedBox(width: 16),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(appName, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text('Versión $appVersion · Android', style: TextStyle(color: AppColors.textDim)),
                ],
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
              onPressed: () => showLicensePage(
                context: context,
                applicationName: appName,
                applicationVersion: appVersion,
                applicationLegalese: '© 2026 Código Dan · GPL-3.0',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
