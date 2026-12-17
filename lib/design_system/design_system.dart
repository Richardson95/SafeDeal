/// SafeDeal's component library.
///
/// One import for every screen:
/// ```dart
/// import 'package:safedeal/design_system/design_system.dart';
/// ```
///
/// Screens must not import `app_palette.dart`. Colour comes from
/// `context.colors` (semantic tokens) so that light/dark and any future
/// rebrand are decided in exactly one place.
library;

export '../core/theme/app_colors.dart';
export '../core/theme/app_dimens.dart';
export '../core/theme/app_theme.dart' show SdOverlay, SdTheme, SdThemeContext;
export '../core/theme/app_typography.dart';
export '../core/utils/formatters.dart';
export 'sd_amount.dart';
export 'sd_button.dart';
export 'sd_card.dart';
export 'sd_chat.dart';
export 'sd_confirm_sheet.dart';
export 'sd_deal_card.dart';
export 'sd_escrow_stepper.dart';
export 'sd_feedback.dart';
export 'sd_logo.dart';
export 'sd_money_field.dart';
export 'sd_photo.dart';
export 'sd_selection.dart';
export 'sd_status_pill.dart';
export 'sd_text_field.dart';
export 'sd_timeline.dart';
export 'sd_trust.dart';
