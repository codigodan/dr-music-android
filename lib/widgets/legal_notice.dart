import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Aviso legal (el mismo del README).
const legalPoints = [
  'DR Music Free es un proyecto personal y educativo, sin fines de lucro. No tiene anuncios, '
      'no cobra nada y no recoge tus datos.',
  'Respeta los derechos de autor de artistas y sellos. No descargues ni compartas contenido '
      'protegido sin permiso.',
  'Respeta los Términos de servicio de YouTube. Eres responsable del uso que le des a la app.',
  'Las letras provienen de LRCLIB y pertenecen a sus autores; solo se muestran para uso personal.',
  'No está afiliado, patrocinado ni respaldado por YouTube ni Google.',
];

class LegalNotice extends StatelessWidget {
  const LegalNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in legalPoints)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 7, right: 10),
                  child: CircleAvatar(radius: 3, backgroundColor: AppColors.accent),
                ),
                Expanded(child: Text(p, style: const TextStyle(color: AppColors.textDim, height: 1.4))),
              ],
            ),
          ),
      ],
    );
  }
}

/// Se muestra una sola vez, la primera vez que se abre la app.
Future<void> showLegalDialog(BuildContext context, VoidCallback onAccept) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface2,
      title: const Text('Antes de empezar'),
      content: const SingleChildScrollView(child: LegalNotice()),
      actions: [
        FilledButton(
          onPressed: () {
            onAccept();
            Navigator.pop(ctx);
          },
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
