import 'package:flutter/foundation.dart';

/// Login com Google só fora do iPhone: a Apple exige "Entrar com Apple" em
/// apps que oferecem login com Google/Facebook (diretriz 4.8 da App Store).
/// No iPhone fica o login com e-mail e senha.
bool get loginComGoogleDisponivel =>
    kIsWeb || defaultTargetPlatform != TargetPlatform.iOS;
