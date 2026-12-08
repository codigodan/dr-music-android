/// Datos de la app y de su repositorio público.
library;

const appName = 'DR Music Free';

/// Autor público de la app (nunca datos personales).
const appAuthor = 'Código Dan';

/// Repositorio público en la organización de GitHub "codigodan" (github.com/codigodan).
const githubOwner = 'codigodan';
const githubRepoName = 'dr-music-android';

/// Cambia a true en la F5, cuando el repositorio sea público y tenga su primer Release.
/// Mientras sea false no se buscan actualizaciones ni se muestra el enlace al código.
const _repoPublished = false;

const String? _githubRepo = _repoPublished ? '$githubOwner/$githubRepoName' : null;

/// Solo para pruebas: --dart-define=UPDATE_REPO=usuario/repositorio.
const _repoForTests = String.fromEnvironment('UPDATE_REPO');

String? get githubRepo => _repoForTests.isNotEmpty ? _repoForTests : _githubRepo;

String? get repoUrl => githubRepo == null ? null : 'https://github.com/$githubRepo';

/// Donaciones voluntarias: botón "Invítame un café" en Acerca de (se oculta si ambos son null).
// ignore: unnecessary_nullable_for_final_variable_declarations
const String? koFiUrl = 'https://ko-fi.com/codigodan';

/// Llave Bre-B tipo alias (nunca el número de celular).
const String? breBKey = null;

bool get donationsEnabled => koFiUrl != null || breBKey != null;
