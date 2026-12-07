/// Datos de la app y de su repositorio público.
library;

const appName = 'DR Music Free';

/// Repositorio en GitHub ("usuario/repositorio"). Se crea en la F5: mientras sea null
/// no se buscan actualizaciones ni se muestra el enlace al código.
const String? _githubRepo = null;

/// Solo para pruebas: --dart-define=UPDATE_REPO=usuario/repositorio.
const _repoForTests = String.fromEnvironment('UPDATE_REPO');

String? get githubRepo => _repoForTests.isNotEmpty ? _repoForTests : _githubRepo;

String? get repoUrl => githubRepo == null ? null : 'https://github.com/$githubRepo';

/// Donaciones voluntarias (F5). Mientras ambos sean null no se muestra el botón "Invítame un café".
const String? koFiUrl = null;

/// Llave Bre-B tipo alias (nunca el número de celular).
const String? breBKey = null;

bool get donationsEnabled => koFiUrl != null || breBKey != null;
