import 'package:flutter/widgets.dart';

import 'gen/l10n.g.dart';

export 'gen/l10n.g.dart';

/// Strings for code without a [BuildContext] (core, AppState); AppState keeps it
/// in sync with the chosen language.
L tr = lookupL(const Locale('ru'));

extension LContext on BuildContext {
  L get t => L.of(this);
}
