import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// Line icons drawn on a 24 by 24 grid.
enum Ico {
  run('M3 17h4l3-5 3 7 3-9 2 4h3'),
  book(
    'M12 6c-2-1.6-5-2-8-2v14c3 0 6 .4 8 2 2-1.6 5-2 8-2V4c-3 0-6 .4-8 2zM12 6v14',
  ),
  leaf('M5 19c0-9 5-14 15-14 0 10-5 15-13 14M5 19c2-5 5-7 9-9'),
  moon('M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z'),
  walk(
    'M11.2 4.5a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0M9 21l3-6-2-3 1-5 4 3 3 1M12 15l3 6M11 7l-4 2-1 4',
  ),
  pot(
    'M5 10h14v7a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3zM2.5 12H5M19 12h2.5M9 6.5V4M12 6.5V3M15 6.5V4',
  ),
  drop('M12 3.5c4 4.5 6 7.3 6 10.5a6 6 0 0 1-12 0c0-3.2 2-6 6-10.5z'),
  pen('M4 20l1-4L16.5 4.5l3 3L8 19z'),
  star('M12 4l2.4 5 5.6.7-4.1 3.8 1.1 5.5-5-2.7-5 2.7 1.1-5.5L4 9.7 9.6 9z'),
  flame(
    'M12 3c1 4 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2.5 1.5-3.5 2-5.5 1.5.5 2 1.5 2.5 2.5C12 9 12.5 6 12 3z',
  ),
  heart(
    'M12 20C6 15.5 3.5 12.3 3.5 9A4.4 4.4 0 0 1 12 7.3 4.4 4.4 0 0 1 20.5 9c0 3.3-2.5 6.5-8.5 11z',
  ),
  sun(
    'M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4',
  ),
  // From Tabler Icons, see assets/licences/tabler-icons.txt.
  weights(
    'M2 12h1'
    'M6 8h-2a1 1 0 0 0 -1 1v6a1 1 0 0 0 1 1h2'
    'M6 7v10a1 1 0 0 0 1 1h1a1 1 0 0 0 1 -1v-10a1 1 0 0 0 -1 -1h-1a1 1 0 0 0 -1 1'
    'M9 12h6'
    'M15 7v10a1 1 0 0 0 1 1h1a1 1 0 0 0 1 -1v-10a1 1 0 0 0 -1 -1h-1a1 1 0 0 0 -1 1'
    'M18 8h2a1 1 0 0 1 1 1v6a1 1 0 0 1 -1 1h-2'
    'M22 12h-1',
  ),
  bike(
    'M2 18a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'
    'M16 18a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'
    'M12 19v-4l-3 -3l5 -4l2 3h3'
    'M13.007 5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0',
  ),
  swim(
    'M14 8a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'
    'M6 11l4 -2l3.5 3l-1.5 2'
    'M3 16.75a2.4 2.4 0 0 0 1 .25a2.4 2.4 0 0 0 2 -1a2.4 2.4 0 0 1 2 -1a2.4 2.4 0 0 1 2 1a2.4 2.4 0 0 0 2 1a2.4 2.4 0 0 0 2 -1a2.4 2.4 0 0 1 2 -1a2.4 2.4 0 0 1 2 1a2.4 2.4 0 0 0 2 1a2.4 2.4 0 0 0 1 -.25',
  ),
  bed(
    'M5 9a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'
    'M22 17v-3h-20'
    'M2 8v9'
    'M12 14h10v-2a3 3 0 0 0 -3 -3h-7v5',
  ),
  pray(
    'M10 6a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'
    'M7 20h8l-4 -4v-7l4 3l2 -2',
  ),
  apple(
    'M4 11.319c0 3.102 .444 5.319 2.222 7.978c1.351 1.797 3.156 2.247 5.08 .988c.426 -.268 .97 -.268 1.397 0c1.923 1.26 3.728 .809 5.079 -.988c1.778 -2.66 2.222 -4.876 2.222 -7.977c0 -2.661 -1.99 -5.32 -4.444 -5.32c-1.267 0 -2.41 .693 -3.22 1.44a.5 .5 0 0 1 -.672 0c-.809 -.746 -1.953 -1.44 -3.22 -1.44c-2.454 0 -4.444 2.66 -4.444 5.319'
    'M7 12c0 -1.47 .454 -2.34 1.5 -3'
    'M12 7c0 -1.2 .867 -4 3 -4',
  ),
  yoga(
    'M4 20h4l1.5 -3'
    'M17 20l-1 -5h-5l1 -7'
    'M4 10l4 -1l4 -1l4 1.5l4 1.5'
    'M10.007 5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0',
  ),
  football(
    'M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0'
    'M12 7l4.76 3.45l-1.76 5.55h-6l-1.76 -5.55l4.76 -3.45'
    'M12 7v-4m3 13l2.5 3m-.74 -8.55l3.74 -1.45m-11.44 7.05l-2.56 2.95m.74 -8.55l-3.74 -1.45',
  ),
  breathe(
    'M5 8h8.5a2.5 2.5 0 1 0 -2.34 -3.24'
    'M3 12h15.5a2.5 2.5 0 1 1 -2.34 3.24'
    'M4 16h5.5a2.5 2.5 0 1 1 -2.34 3.24',
  ),
  brain(
    'M15.5 13a3.5 3.5 0 0 0 -3.5 3.5v1a3.5 3.5 0 0 0 7 0v-1.8'
    'M8.5 13a3.5 3.5 0 0 1 3.5 3.5v1a3.5 3.5 0 0 1 -7 0v-1.8'
    'M17.5 16a3.5 3.5 0 0 0 0 -7h-.5'
    'M19 9.3v-2.8a3.5 3.5 0 0 0 -7 0'
    'M6.5 16a3.5 3.5 0 0 1 0 -7h.5'
    'M5 9.3v-2.8a3.5 3.5 0 0 1 7 0v10',
  ),
  smile(
    'M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0'
    'M9 10l.01 0'
    'M15 10l.01 0'
    'M9.5 15a3.5 3.5 0 0 0 5 0',
  ),
  mosque(
    'M3 21h7v-2a2 2 0 1 1 4 0v2h7'
    'M4 21v-10'
    'M20 21v-10'
    'M4 16h3v-3h10v3h3'
    'M17 13a5 5 0 0 0 -10 0'
    'M21 10.5c0 -.329 -.077 -.653 -.224 -.947l-.776 -1.553l-.776 1.553a2.118 2.118 0 0 0 -.224 .947a.5 .5 0 0 0 .5 .5h1a.5 .5 0 0 0 .5 -.5'
    'M5 10.5c0 -.329 -.077 -.653 -.224 -.947l-.776 -1.553l-.776 1.553a2.118 2.118 0 0 0 -.224 .947a.5 .5 0 0 0 .5 .5h1a.5 .5 0 0 0 .5 -.5'
    'M12 2a2 2 0 1 0 2 2'
    'M12 6v2',
  ),
  pill(
    'M4.5 12.5l8 -8a4.94 4.94 0 0 1 7 7l-8 8a4.94 4.94 0 0 1 -7 -7'
    'M8.5 8.5l7 7',
  ),
  tooth(
    'M12 5.5c-1.074 -.586 -2.583 -1.5 -4 -1.5c-2.1 0 -4 1.247 -4 5c0 4.899 1.056 8.41 2.671 10.537c.573 .756 1.97 .521 2.567 -.236c.398 -.505 .819 -1.439 1.262 -2.801c.292 -.771 .892 -1.504 1.5 -1.5c.602 0 1.21 .737 1.5 1.5c.443 1.362 .864 2.295 1.262 2.8c.597 .759 2 .993 2.567 .237c1.615 -2.127 2.671 -5.637 2.671 -10.537c0 -3.74 -1.908 -5 -4 -5c-1.423 0 -2.92 .911 -4 1.5'
    'M12 5.5l3 1.5',
  ),
  bath(
    'M4 12h16a1 1 0 0 1 1 1v3a4 4 0 0 1 -4 4h-10a4 4 0 0 1 -4 -4v-3a1 1 0 0 1 1 -1'
    'M6 12v-7a2 2 0 0 1 2 -2h3v2.25'
    'M4 21l1 -1.5'
    'M20 21l-1 -1.5',
  ),
  salad(
    'M4 11h16a1 1 0 0 1 1 1v.5c0 1.5 -2.517 5.573 -4 6.5v1a1 1 0 0 1 -1 1h-8a1 1 0 0 1 -1 -1v-1c-1.687 -1.054 -4 -5 -4 -6.5v-.5a1 1 0 0 1 1 -1'
    'M18.5 11c.351 -1.017 .426 -2.236 .5 -3.714v-1.286h-2.256c-2.83 0 -4.616 .804 -5.64 2.076'
    'M5.255 11.008a12.204 12.204 0 0 1 -.255 -2.008v-1h1.755c.98 0 1.801 .124 2.479 .35'
    'M8 8l1 -4l4 2.5'
    'M13 11v-.5a2.5 2.5 0 1 0 -5 0v.5',
  ),
  coffee(
    'M3 14c.83 .642 2.077 1.017 3.5 1c1.423 .017 2.67 -.358 3.5 -1c.83 -.642 2.077 -1.017 3.5 -1c1.423 -.017 2.67 .358 3.5 1'
    'M8 3a2.4 2.4 0 0 0 -1 2a2.4 2.4 0 0 0 1 2'
    'M12 3a2.4 2.4 0 0 0 -1 2a2.4 2.4 0 0 0 1 2'
    'M3 10h14v5a6 6 0 0 1 -6 6h-2a6 6 0 0 1 -6 -6v-5'
    'M16.746 16.726a3 3 0 1 0 .252 -5.555',
  ),
  noSweets(
    'M11.174 7.17l.119 -.12a2 2 0 0 1 2.828 0l2.829 2.83a2 2 0 0 1 0 2.828l-.124 .124m-2 2l-2.123 2.123a2 2 0 0 1 -2.828 0l-2.829 -2.831a2 2 0 0 1 0 -2.828l2.113 -2.112'
    'M16.243 9.172l3.086 -.772a1.5 1.5 0 0 0 .697 -2.516l-2.216 -2.217a1.5 1.5 0 0 0 -2.44 .47l-1.248 2.913'
    'M9.172 16.243l-.772 3.086a1.5 1.5 0 0 1 -2.516 .697l-2.217 -2.216a1.5 1.5 0 0 1 .47 -2.44l2.913 -1.248'
    'M3 3l18 18',
  ),
  noSmoking(
    'M8 13l0 4'
    'M16 5v.5a2 2 0 0 0 2 2a2 2 0 0 1 2 2v.5'
    'M3 3l18 18'
    'M17 13h3a1 1 0 0 1 1 1v2c0 .28 -.115 .533 -.3 .714m-3.7 .286h-13a1 1 0 0 1 -1 -1v-2a1 1 0 0 1 1 -1h9',
  ),
  noAlcohol(
    'M7 7v1.111c0 1.242 .29 2.467 .845 3.578l.31 .622a8 8 0 0 1 .845 3.578v4.111h6v-4.111a8 8 0 0 1 .045 -.85m.953 -3.035l.157 -.315a8 8 0 0 0 .845 -3.578v-4.111h-9'
    'M7 8h1m4 0h5'
    'M3 3l18 18',
  ),
  noPhone(
    'M7.159 3.185c.256 -.119 .54 -.185 .841 -.185h8a2 2 0 0 1 2 2v9m0 4v1a2 2 0 0 1 -2 2h-8a2 2 0 0 1 -2 -2v-13'
    'M11 4h2'
    'M3 3l18 18'
    'M12 17v.01',
  ),
  phone(
    'M5 4h4l2 5l-2.5 1.5a11 11 0 0 0 5 5l1.5 -2.5l5 2v4a2 2 0 0 1 -2 2a16 16 0 0 1 -15 -15a2 2 0 0 1 2 -2',
  ),
  care(
    'M19.5 12.572l-7.5 7.428l-7.5 -7.428a5 5 0 1 1 7.5 -6.566a5 5 0 1 1 7.5 6.572'
    'M12 6l-3.293 3.293a1 1 0 0 0 0 1.414l.543 .543c.69 .69 1.81 .69 2.5 0l1 -1a3.182 3.182 0 0 1 4.5 0l2.25 2.25'
    'M12.5 15.5l2 2'
    'M15 13l2 2',
  ),
  paw(
    'M14.7 13.5c-1.1 -2 -1.441 -2.5 -2.7 -2.5c-1.259 0 -1.736 .755 -2.836 2.747c-.942 1.703 -2.846 1.845 -3.321 3.291c-.097 .265 -.145 .677 -.143 .962c0 1.176 .787 2 1.8 2c1.259 0 3 -1 4.5 -1s3.241 1 4.5 1c1.013 0 1.8 -.823 1.8 -2c0 -.285 -.049 -.697 -.146 -.962c-.475 -1.451 -2.512 -1.835 -3.454 -3.538'
    'M20.188 8.082a1.039 1.039 0 0 0 -.406 -.082h-.015c-.735 .012 -1.56 .75 -1.993 1.866c-.519 1.335 -.28 2.7 .538 3.052c.129 .055 .267 .082 .406 .082c.739 0 1.575 -.742 2.011 -1.866c.516 -1.335 .273 -2.7 -.54 -3.052l-.001 0'
    'M9.474 9c.055 0 .109 0 .163 -.011c.944 -.128 1.533 -1.346 1.32 -2.722c-.203 -1.297 -1.047 -2.267 -1.932 -2.267c-.055 0 -.109 0 -.163 .011c-.944 .128 -1.533 1.346 -1.32 2.722c.204 1.293 1.048 2.267 1.933 2.267'
    'M16.456 6.733c.214 -1.376 -.375 -2.594 -1.32 -2.722a1.164 1.164 0 0 0 -.162 -.011c-.885 0 -1.728 .97 -1.93 2.267c-.214 1.376 .375 2.594 1.32 2.722c.054 .007 .108 .011 .162 .011c.885 0 1.73 -.974 1.93 -2.267'
    'M5.69 12.918c.816 -.352 1.054 -1.719 .536 -3.052c-.436 -1.124 -1.271 -1.866 -2.009 -1.866c-.14 0 -.277 .027 -.407 .082c-.816 .352 -1.054 1.719 -.536 3.052c.436 1.124 1.271 1.866 2.009 1.866c.14 0 .277 -.027 .407 -.082',
  ),
  home(
    'M5 12l-2 0l9 -9l9 9l-2 0'
    'M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2 -2v-7'
    'M9 21v-6a2 2 0 0 1 2 -2h2a2 2 0 0 1 2 2v6',
  ),
  laundry(
    'M3.486 8.965c.168 .02 .34 .033 .514 .035c.79 .009 1.539 -.178 2 -.5c.461 -.32 1.21 -.507 2 -.5c.79 -.007 1.539 .18 2 .5c.461 .322 1.21 .509 2 .5c.79 .009 1.539 -.178 2 -.5c.461 -.32 1.21 -.507 2 -.5c.79 -.007 1.539 .18 2 .5c.461 .322 1.21 .509 2 .5c.17 0 .339 -.014 .503 -.034'
    'M3 6l1.721 10.329a2 2 0 0 0 1.973 1.671h10.612a2 2 0 0 0 1.973 -1.671l1.721 -10.329',
  ),
  plant(
    'M7 15h10v4a2 2 0 0 1 -2 2h-6a2 2 0 0 1 -2 -2v-4'
    'M12 9a6 6 0 0 0 -6 -6h-3v2a6 6 0 0 0 6 6h3'
    'M12 11a6 6 0 0 1 6 -6h3v1a6 6 0 0 1 -6 6h-3'
    'M12 15l0 -6',
  ),
  cart(
    'M4 19a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'
    'M15 19a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'
    'M17 17h-11v-14h-2'
    'M6 5l14 1l-1 7h-13',
  ),
  savings(
    'M15 11v.01'
    'M5.173 8.378a3 3 0 1 1 4.656 -1.377'
    'M16 4v3.803a6.019 6.019 0 0 1 2.658 3.197h1.341a1 1 0 0 1 1 1v2a1 1 0 0 1 -1 1h-1.342c-.336 .95 -.907 1.8 -1.658 2.473v2.027a1.5 1.5 0 0 1 -3 0v-.583a6.04 6.04 0 0 1 -1 .083h-4a6.04 6.04 0 0 1 -1 -.083v.583a1.5 1.5 0 0 1 -3 0v-2l0 -.027a6 6 0 0 1 4 -10.473h2.5l4.5 -3',
  ),
  study(
    'M22 9l-10 -4l-10 4l10 4l10 -4v6'
    'M6 10.6v5.4a6 3 0 0 0 12 0v-5.4',
  ),
  language(
    'M9 6.371c0 4.418 -2.239 6.629 -5 6.629'
    'M4 6.371h7'
    'M5 9c0 2.144 2.252 3.908 6 4'
    'M12 20l4 -9l4 9'
    'M19.1 18h-6.2'
    'M6.694 3l.793 .582',
  ),
  code(
    'M7 8l-4 4l4 4'
    'M17 8l4 4l-4 4'
    'M14 4l-4 16',
  ),
  tasks(
    'M9.615 20h-2.615a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2h8a2 2 0 0 1 2 2v8'
    'M14 19l2 2l4 -4'
    'M9 8h4'
    'M9 12h2',
  ),
  music(
    'M3 17a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'
    'M13 17a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'
    'M9 17v-13h10v13'
    'M9 8h10',
  ),
  art(
    'M12 21a9 9 0 0 1 0 -18c4.97 0 9 3.582 9 8c0 1.06 -.474 2.078 -1.318 2.828c-.844 .75 -1.989 1.172 -3.182 1.172h-2.5a2 2 0 0 0 -1 3.75a1.3 1.3 0 0 1 -1 2.25'
    'M7.5 10.5a1 1 0 1 0 2 0a1 1 0 1 0 -2 0'
    'M11.5 7.5a1 1 0 1 0 2 0a1 1 0 1 0 -2 0'
    'M15.5 10.5a1 1 0 1 0 2 0a1 1 0 1 0 -2 0',
  ),
  camera(
    'M5 7h1a2 2 0 0 0 2 -2a1 1 0 0 1 1 -1h6a1 1 0 0 1 1 1a2 2 0 0 0 2 2h1a2 2 0 0 1 2 2v9a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-9a2 2 0 0 1 2 -2'
    'M9 13a3 3 0 1 0 6 0a3 3 0 0 0 -6 0',
  ),
  // Only for the app itself.
  today(
    'M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0M8.5 12.2l2.5 2.5 4.5-5',
  ),
  grid(
    'M5.5 4h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M15 4h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M5.5 13.5h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M15 13.5h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z',
  ),
  gear(
    'M4 7h9M17 7h3M4 17h3M11 17h9M13 7a2 2 0 1 0 4 0a2 2 0 1 0 -4 0M7 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0',
  ),
  people(
    'M5.5 8a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0M2.5 20c.5-4 3-6 6.5-6s6 2 6.5 6M16 5a3.5 3.5 0 0 1 0 6.5M18 14.5c2 .8 3.2 2.7 3.5 5.5',
  ),
  flag('M6 21V4M6 5h12l-2.5 4 2.5 4H6'),
  lock(
    'M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9a2.5 2.5 0 0 1-2.5-2.5v-4a2.5 2.5 0 0 1 2.5-2.5zM8 11V8a4 4 0 0 1 8 0v3',
  ),
  bell('M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4'),
  drag('M5 9.5h14M5 14.5h14'),
  plus('M12 5v14M5 12h14'),
  minus('M5 12h14'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  close('M6 6l12 12M18 6L6 18'),
  back('M14.5 5.5L8 12l6.5 6.5'),
  go('M9.5 5.5L16 12l-6.5 6.5'),
  down('M5.5 9.5L12 16l6.5-6.5');

  const Ico(this.data);
  final String data;

  static final _paths = <Ico, Path>{};
  Path get path => _paths.putIfAbsent(this, () {
    final proxy = _Proxy();
    writeSvgPathDataToPath(data, proxy);
    return proxy.path;
  });

  /// The first part of the line, for drawing it bit by bit.
  Path _part(double drawn) {
    final part = Path();
    for (final line in path.computeMetrics()) {
      part.addPath(line.extractPath(0, line.length * drawn), Offset.zero);
    }
    return part;
  }

  /// Draws the icon with its top-left corner at [at], or only as much of its
  /// line as [drawn].
  void paint(
    Canvas canvas,
    Offset at,
    double size,
    Color color, {
    double weight = 1.9,
    double drawn = 1,
  }) {
    if (drawn <= 0) return;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(size / 24)
      ..drawPath(
        drawn >= 1 ? path : _part(drawn),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = weight
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }
}

/// The icons a habit can have, by saved name, with a spoken label. The names
/// are saved with habits, so they can't change. The form shows the first
/// [firstIcons] and the rest on request.
const habitIcons = <String, (Ico, String)>{
  'drop': (Ico.drop, 'Water'),
  'book': (Ico.book, 'Book'),
  'run': (Ico.run, 'Exercise'),
  'leaf': (Ico.leaf, 'Calm'),
  'pen': (Ico.pen, 'Writing'),
  'moon': (Ico.moon, 'Night'),
  'walk': (Ico.walk, 'Walk'),
  'pot': (Ico.pot, 'Cooking'),
  'sun': (Ico.sun, 'Morning'),
  'heart': (Ico.heart, 'Health'),
  'flame': (Ico.flame, 'Energy'),
  'star': (Ico.star, 'Star'),
  'weights': (Ico.weights, 'Weights'),
  'bike': (Ico.bike, 'Cycling'),
  'swim': (Ico.swim, 'Swimming'),
  'bed': (Ico.bed, 'Bed'),
  'pray': (Ico.pray, 'Prayer'),
  'apple': (Ico.apple, 'Fruit'),
  'yoga': (Ico.yoga, 'Stretching'),
  'football': (Ico.football, 'Football'),
  'breathe': (Ico.breathe, 'Breathing'),
  'brain': (Ico.brain, 'Mind'),
  'smile': (Ico.smile, 'Gratitude'),
  'mosque': (Ico.mosque, 'Mosque'),
  'pill': (Ico.pill, 'Medicine'),
  'tooth': (Ico.tooth, 'Teeth'),
  'bath': (Ico.bath, 'Bath'),
  'salad': (Ico.salad, 'Salad'),
  'coffee': (Ico.coffee, 'Coffee'),
  'noSweets': (Ico.noSweets, 'No sweets'),
  'noSmoking': (Ico.noSmoking, 'No smoking'),
  'noAlcohol': (Ico.noAlcohol, 'No alcohol'),
  'noPhone': (Ico.noPhone, 'Phone away'),
  'phone': (Ico.phone, 'Call'),
  'care': (Ico.care, 'Kindness'),
  'paw': (Ico.paw, 'Pet'),
  'home': (Ico.home, 'Home'),
  'laundry': (Ico.laundry, 'Laundry'),
  'plant': (Ico.plant, 'Plants'),
  'cart': (Ico.cart, 'Shopping'),
  'savings': (Ico.savings, 'Savings'),
  'study': (Ico.study, 'Study'),
  'language': (Ico.language, 'Language'),
  'code': (Ico.code, 'Coding'),
  'tasks': (Ico.tasks, 'Tasks'),
  'music': (Ico.music, 'Music'),
  'art': (Ico.art, 'Art'),
  'camera': (Ico.camera, 'Photos'),
};

const firstIcons = 18;

Ico habitIcon(String name) => habitIcons[name]?.$1 ?? Ico.star;

class LineIcon extends StatelessWidget {
  const LineIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color,
    this.weight = 1.9,
  });

  final Ico icon;
  final double size, weight;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(
      icon,
      color ?? DefaultTextStyle.of(context).style.color!,
      weight,
    ),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color, this.weight);
  final Ico icon;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) =>
      icon.paint(canvas, Offset.zero, size.width, color, weight: weight);

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color || old.weight != weight;
}

class _Proxy extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
