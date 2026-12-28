import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'tokens.dart';

const _ring = '<circle cx="12" cy="12" r="9"/>';
const _wifi = '<path d="M3 9a13 13 0 0 1 18 0M6 12.5a8.5 8.5 0 0 1 12 0M9 16a4 4 0 0 1 6 0"/><path d="M12 19.5v.01"/>';

/// The AgriNex stroke icon set (24 × 24), copied from the design source.
enum Ic {
  leaf('<path d="M5 19c0-8 5-14 15-15-1 10-7 15-15 15Z"/><path d="M5 19 13 11"/>'),
  seedling('<path d="M12 21v-9"/><path d="M12 12C12 8 9 6 5 6c0 4 3 6 7 6Z"/><path d="M12 14c0-4 3-6 7-6 0 4-3 6-7 6Z"/>'),
  droplet('<path d="M12 3s6 6.5 6 11a6 6 0 0 1-12 0c0-4.5 6-11 6-11Z"/>'),
  thermometer('<path d="M14 14.8V5a2 2 0 0 0-4 0v9.8a4 4 0 1 0 4 0Z"/><path d="M12 10v7"/>'),
  ph('<rect x="3" y="4" width="18" height="16" rx="4"/><path d="M7 15V9h2a1.5 1.5 0 0 1 0 3H7M13 9v6M17 9v6M13 12h4"/>'),
  humidity('<path d="M8 4s4 4.5 4 7.5a4 4 0 0 1-8 0C4 8.5 8 4 8 4Z"/><path d="M17 11s3 3.2 3 5.3a3 3 0 0 1-6 0c0-2.1 3-5.3 3-5.3Z"/>'),
  pump('<rect x="4" y="9" width="10" height="11" rx="2"/><path d="M14 13h4a2 2 0 0 1 2 2v1M9 9V5h5M20 19v.5"/>'),
  camera('<path d="M4 8a2 2 0 0 1 2-2h2l1.5-2h5L16 6h2a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2Z"/><circle cx="12" cy="13" r="3.5"/>'),
  gallery('<rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="9" cy="10" r="1.5"/><path d="m4 18 5-5 4 4 3-3 4 4"/>'),
  calendar('<rect x="4" y="5" width="16" height="15" rx="3"/><path d="M4 10h16M9 3v4M15 3v4"/>'),
  bell('<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15Z"/><path d="M10 20a2 2 0 0 0 4 0"/>'),
  user('<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'),
  pin('<path d="M12 21s7-6 7-11.5a7 7 0 0 0-14 0C5 15 12 21 12 21Z"/><circle cx="12" cy="9.5" r="2.5"/>'),
  qr('<rect x="4" y="4" width="6" height="6" rx="1.5"/><rect x="14" y="4" width="6" height="6" rx="1.5"/><rect x="4" y="14" width="6" height="6" rx="1.5"/><path d="M14 14h2v2M20 14v.01M14 20h2M18 18h2v2"/>'),
  wifi(_wifi),
  report('<path d="M7 3h7l5 5v11a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z"/><path d="M14 3v5h5M9 13h6M9 17h4"/>'),
  money('<rect x="3" y="6" width="18" height="12" rx="3"/><circle cx="12" cy="12" r="2.5"/><path d="M7 12h.01M17 12h.01"/>'),
  settings('<circle cx="12" cy="12" r="3"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6 7 7M17 17l1.4 1.4M5.6 18.4 7 17M17 7l1.4-1.4"/>'),
  help('$_ring<path d="M9.5 9.5a2.5 2.5 0 0 1 4.6 1.3c0 1.7-2.1 2-2.1 3.5M12 17.5v.01"/>'),
  home('<path d="M4 11 12 4l8 7v8a2 2 0 0 1-2 2h-3v-6H9v6H6a2 2 0 0 1-2-2Z"/>'),
  chevron('<path d="m6 9 6 6 6-6"/>'),
  right('<path d="m9 6 6 6-6 6"/>'),
  search('<circle cx="11" cy="11" r="6.5"/><path d="m20 20-4.2-4.2"/>'),
  up('<path d="M7 14l5-5 5 5"/>'),
  check('<path d="m5 12.5 4.5 4.5L19 7.5"/>'),
  close('<path d="M6 6l12 12M18 6 6 18"/>'),
  alert('<path d="M12 4 2.5 20h19Z"/><path d="M12 10v4M12 17v.01"/>'),
  info('$_ring<path d="M12 11v6M12 7.5v.01"/>'),
  upload('<path d="M12 16V5M7 10l5-5 5 5"/><path d="M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2"/>'),
  star('<path d="m12 4 2.4 5 5.4.6-4 3.7 1.1 5.4L12 16l-4.9 2.7 1.1-5.4-4-3.7 5.4-.6Z"/>'),
  grid('<rect x="4" y="4" width="7" height="7" rx="2"/><rect x="13" y="4" width="7" height="7" rx="2"/><rect x="4" y="13" width="7" height="7" rx="2"/><rect x="13" y="13" width="7" height="7" rx="2"/>'),
  filter('<path d="M4 6h16M7 12h10M10 18h4"/>'),
  plus('<path d="M12 5v14M5 12h14"/>'),
  minus('<path d="M5 12h14"/>'),
  chevronLeft('<path d="M14.5 4.5 7 12l7.5 7.5"/>'),
  checkCircle('$_ring<path d="m8 12.3 2.7 2.7L16 9.6"/>'),
  xCircle('$_ring<path d="m9 9 6 6M15 9l-6 6"/>'),
  clock('$_ring<path d="M12 7.5V12l3 2"/>'),
  wifiOff('$_wifi<path d="M4.5 3.5 19.5 20.5" stroke-width="2.2"/>'),
  pause('$_ring<path d="M10 9v6M14 9v6"/>'),
  eye('<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z"/><circle cx="12" cy="12" r="2.8"/>'),
  phone('<path d="M6.5 3.5h3l1.5 4-2 1.3a10 10 0 0 0 6.2 6.2l1.3-2 4 1.5v3a2 2 0 0 1-2 2A16.5 16.5 0 0 1 4.5 5.5a2 2 0 0 1 2-2Z"/>'),
  lock('<rect x="5" y="10.5" width="14" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5"/>'),
  logout('<path d="M14 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3"/><path d="M10 8l-4 4 4 4M6 12h9"/>'),
  share('<path d="M12 15V4M8 7.5 12 4l4 3.5"/><path d="M7 11H6a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-6a2 2 0 0 0-2-2h-1"/>'),
  download('<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5"/><path d="M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2"/>'),
  flash('<path d="M13 3 5 13.5h6L10 21l8-10.5h-6Z"/>'),
  more('<circle cx="12" cy="6" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="12" cy="18" r="1.2"/>'),
  navigate('<path d="m4 11 16-7-7 16-2-7Z"/>'),
  grain('<path d="M12 21V8"/><path d="M12 8c-2.2-.6-3.5-2.3-3.5-4.5 2.2.4 3.5 2.1 3.5 4.5ZM12 8c2.2-.6 3.5-2.3 3.5-4.5-2.2.4-3.5 2.1-3.5 4.5ZM12 13c-2.4-.5-4-2.3-4-4.6 2.4.4 4 2.2 4 4.6ZM12 13c2.4-.5 4-2.3 4-4.6-2.4.4-4 2.2-4 4.6ZM12 18c-2.4-.5-4-2.3-4-4.6 2.4.4 4 2.2 4 4.6ZM12 18c2.4-.5 4-2.3 4-4.6-2.4.4-4 2.2-4 4.6Z"/>'),
  message('<path d="M4 6.5A2.5 2.5 0 0 1 6.5 4h11A2.5 2.5 0 0 1 20 6.5v8a2.5 2.5 0 0 1-2.5 2.5H10l-4.5 3.5V17A2.5 2.5 0 0 1 4 14.5Z"/><path d="M8 9h8M8 12.5h5"/>'),
  mail('<rect x="3" y="5.5" width="18" height="13" rx="2.5"/><path d="m4 7.5 8 6 8-6"/>'),
  shield('<path d="m12 3-7 3v5c0 4.5 3 8 7 10 4-2 7-5.5 7-10V6Z"/>'),
  card('<rect x="3" y="5.5" width="18" height="13" rx="2.5"/><path d="M3 10h18M7 14.5h3"/>'),
  smartphone('<rect x="6.5" y="2.5" width="11" height="19" rx="2.5"/><path d="M10.5 18.5h3"/>');

  const Ic(this.svg);
  final String svg;
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 24, this.color = C.ink, this.stroke = 1.8, this.filled = false});
  final Ic icon;
  final double size, stroke;
  final Color color;
  final bool filled;
  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="${filled ? '#000' : 'none'}" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${icon.svg}</svg>',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        excludeFromSemantics: true,
      );
}
