import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

import 'path.dart';

/// 桌面、导航与常用文件命令。使用统一的 16 格笔画，不要求设备安装图标字体。
/// 每项直接记录 SVG 路径。轮廓随控件缩放，实心部分不受描边宽度影响。
enum WinSymbol {
  windows(fill: 'M0 0 H7.5 V7.5 H0 Z M0 8.5 H7.5 V16 H0 Z M8.5 0 H16 V7.5 H8.5 Z M8.5 8.5 H16 V16 H8.5 Z'),
  search(stroke: 'M4.25 6.4 A5.35 5.35 0 0 1 14.95 6.4 A5.35 5.35 0 0 1 4.25 6.4 Z M0.5 15.5 L5.85 10.15'),
  taskView(stroke: 'M2.5 3.5 H13.5 V12.5 H2.5 Z M0.5 3 V13 M15.5 3 V13 M3 6.5 H13'),
  menu(stroke: 'M0 3.5 H16 M0 8.5 H16 M0 13.5 H16'),
  more(
    fill:
        'M1.4 8 A1.1 1.1 0 0 1 3.6 8 A1.1 1.1 0 0 1 1.4 8 Z '
        'M6.9 8 A1.1 1.1 0 0 1 9.1 8 A1.1 1.1 0 0 1 6.9 8 Z '
        'M12.4 8 A1.1 1.1 0 0 1 14.6 8 A1.1 1.1 0 0 1 12.4 8 Z',
  ),
  settings(
    stroke:
        'M13.2199 5.8378 L13.9291 6.7964 L15.4747 6.9362 V9.0638 L13.9291 9.2036 L13.2199 10.1622 '
        'L13.0436 11.3414 L14.0376 12.5332 L12.5332 14.0376 L11.3414 13.0436 L10.1622 13.2199 '
        'L9.2036 13.9291 L9.0638 15.4747 H6.9362 L6.7964 13.9291 L5.8378 13.2199 L4.6586 13.0436 '
        'L3.4668 14.0376 L1.9624 12.5332 L2.9564 11.3414 L2.7801 10.1622 L2.0709 9.2036 L0.5253 9.0638 '
        'V6.9362 L2.0709 6.7964 L2.7801 5.8378 L2.9564 4.6586 L1.9624 3.4668 L3.4668 1.9624 '
        'L4.6586 2.9564 L5.8378 2.7801 L6.7964 2.0709 L6.9362 0.5253 H9.0638 L9.2036 2.0709 '
        'L10.1622 2.7801 L11.3414 2.9564 L12.5332 1.9624 L14.0376 3.4668 L13.0436 4.6586 Z '
        'M5.4 8 A2.6 2.6 0 0 1 10.6 8 A2.6 2.6 0 0 1 5.4 8 Z',
  ),
  power(stroke: 'M11.011 3.5231 A6.25 6.25 0 1 1 4.989 3.5231 M8 0.25 V8.5'),
  person(
    stroke:
        'M4.7 4.5 A3.3 3.3 0 0 1 11.3 4.5 A3.3 3.3 0 0 1 4.7 4.5 Z '
        'M1.862 15.06 A6.138 6.138 0 0 1 14.138 15.06',
  ),
  people(
    stroke:
        'M3.05 5.5 A2.55 2.55 0 0 1 8.15 5.5 A2.55 2.55 0 0 1 3.05 5.5 Z '
        'M0.857 13.66 A4.743 4.743 0 0 1 10.343 13.66 M8.7718 1.8966 A2.6 2.6 0 1 1 10.0553 6.5885 '
        'M9.2747 7.4132 A4.7 4.7 0 0 1 15 12',
  ),
  home(stroke: 'M0.35 8 L8 0.5 L15.65 8 M2.5 6 V15.5 H6.5 V10 H9.5 V15.5 H13.5 V6'),
  monitor(stroke: 'M0.5 1.5 H15.5 V11.5 H0.5 Z M8 12 V14.5 M4 14.5 H12'),
  bell(
    stroke:
        'M1 12.5 Q3.5 11 3.5 8 V6 A4.5 4.5 0 0 1 12.5 6 V8 Q12.5 11 15 12.5 Z M8 0 V1.5 '
        'M10 13 A2 2 0 0 1 6 13',
  ),
  calendar(
    stroke: 'M1.5 2.5 H14.5 V15.5 H1.5 Z M2 5.5 H14 M4.5 0 V4 M11.5 0 V4',
    fill:
        'M4 8 H5.5 V9.5 H4 Z M4 11 H5.5 V12.5 H4 Z M7.25 8 H8.75 V9.5 H7.25 Z '
        'M7.25 11 H8.75 V12.5 H7.25 Z M10.5 8 H12 V9.5 H10.5 Z M10.5 11 H12 V12.5 H10.5 Z',
  ),
  clock(stroke: 'M1 8 A7 7 0 0 1 15 8 A7 7 0 0 1 1 8 Z M8 3 V8.2 L11.3 10.4'),
  wifi(
    stroke:
        'M5.1716 10.6716 A4 4 0 0 1 10.8284 10.6716 M2.7674 8.2674 A7.4 7.4 0 0 1 13.2326 8.2674 '
        'M0.3632 5.8632 A10.8 10.8 0 0 1 15.6368 5.8632',
    fill: 'M6.8 13 A1.2 1.2 0 0 1 9.2 13 A1.2 1.2 0 0 1 6.8 13 Z',
  ),
  ethernet(stroke: 'M8 11.5 H0.5 V1.5 H15.5 V8 M5 12 V14.5 H8 M10 9.5 H15 V12.7 H14 V14.5 H11 V12.7 H10 Z'),
  battery(stroke: 'M0.5 4.5 H13.5 V11.5 H0.5 Z', fill: 'M2 6 H11 V10 H2 Z M14.5 6.5 H16 V9.5 H14.5 Z'),
  volume(
    stroke:
        'M0.5 5.5 H3 L7 0.95 V15.05 L3 10.5 H0.5 Z M9.2503 6.0161 A3 3 0 0 1 9.2503 9.9839 '
        'M11.2756 4.2305 A5.7 5.7 0 0 1 11.2756 11.7695 M13.3009 2.445 A8.4 8.4 0 0 1 13.3009 13.555',
  ),
  mute(stroke: 'M0.5 5.5 H3 L7 0.95 V15.05 L3 10.5 H0.5 Z M10 5.5 L15.5 11 M10 11 L15.5 5.5'),
  message(stroke: 'M0.5 1.5 H15.5 V12.5 H11 L8 15.5 L5 12.5 H0.5 Z'),
  shield(stroke: 'M8 0.75 L14.5 3 V6 Q14.5 12 8 15.4 Q1.5 12 1.5 6 V3 Z M4.5 7.5 L7 10 L11.5 5.5'),
  lock(
    stroke:
        'M2.5 6.5 H13.5 V15.5 H2.5 Z M4.4 4.2 A3.6 3.6 0 0 1 11.6 4.2 M4.4 4.2 V6.5 M11.6 4.2 V6.5 '
        'M8 10 V12.5',
  ),
  eye(stroke: 'M0.4 8 Q8 -1 15.6 8 Q8 17 0.4 8 M5.5 8 A2.5 2.5 0 0 1 10.5 8 A2.5 2.5 0 0 1 5.5 8 Z'),
  pin(stroke: 'M5.8 4.6 L11 0.5 L15.5 5 L11.3 10.2 L11.4 13.6 L2.4 4.6 Z M6.9 9.1 L0.6 15.4'),
  unpin(
    stroke:
        'M5.8 4.6 L11 0.5 L15.5 5 L11.3 10.2 L11.4 13.6 L2.4 4.6 Z M6.9 9.1 L0.6 15.4 '
        'M0.5 0.5 L15.5 15.5',
  ),
  left(stroke: 'M11 14 L5 8 L11 2'),
  right(stroke: 'M5 2 L11 8 L5 14'),
  up(stroke: 'M2 11 L8 5 L14 11'),
  down(stroke: 'M14 5 L8 11 L2 5'),
  back(stroke: 'M15 7.5 H1.5 M7.75 13.75 L1.5 7.5 L7.75 1.25'),
  forward(stroke: 'M1 8.5 H14.5 M8.25 2.25 L14.5 8.5 L8.25 14.75'),
  parent(stroke: 'M8.5 15 V1.5 M2.25 7.75 L8.5 1.5 L14.75 7.75'),
  refresh(stroke: 'M14.5813 6.7445 A6.7 6.7 0 1 1 12.5865 3.1159 M8 3.5 H13 V0.1'),
  sync(
    stroke:
        'M1.2533 7.788 A6.75 6.75 0 0 1 13.201 3.6974 M8 3.5 H13.5 V0.1 '
        'M14.7467 8.212 A6.75 6.75 0 0 1 2.799 12.3026 M8 12.5 H2.5 V15.9',
  ),
  close(stroke: 'M2 2 L14 14 M2 14 L14 2'),
  add(stroke: 'M1 8 H15 M8 1 V15'),
  remove(stroke: 'M1 8 H15'),
  check(stroke: 'M0.8 8.5 L5.4 13 L15.2 3'),
  maximize(stroke: 'M1.5 1.5 H14.5 V14.5 H1.5 Z'),
  restore(stroke: 'M1.5 4.5 H11.5 V14.5 H1.5 Z M4.5 4.5 V1.5 H14.5 V11.5 H11.5'),
  document(stroke: 'M2.5 0.5 H9.5 L13.5 4.5 V15.5 H2.5 Z M9.5 0.5 V4.5 H13.5 M5 8.5 H11 M5 11.5 H10'),
  folder(stroke: 'M0.5 14.5 V2.5 H6 L8 4.5 H15.5 V14.5 Z M1 6.5 H15'),
  newFolder(stroke: 'M0.5 14.5 V2.5 H6 L8 4.5 H15.5 V14.5 Z M1 6.5 H15 M8 8 V13 M5.5 10.5 H10.5'),
  download(stroke: 'M7.5 1 V14.5 M13.75 8.25 L7.5 14.5 L1.25 8.25 M15.5 15.5 H0.5'),
  upload(stroke: 'M8.5 15 V1.5 M2.25 7.75 L8.5 1.5 L14.75 7.75 M0.5 0.5 H15.5'),
  delete(stroke: 'M3 3.5 L4 15.5 H12 L13 3.5 M1 3.5 H15 M6 3 V1 H10 V3 M6.5 6 V13 M9.5 6 V13'),
  backspace(stroke: 'M0.6 8 L5.5 2.8 H15.3 V13.2 H5.5 Z M7.4 5.8 L11.8 10.2 M7.4 10.2 L11.8 5.8'),
  copy(stroke: 'M5.5 4.5 H14.5 V15.5 H5.5 Z M3 11.5 H1.5 V0.5 H10.5 V2.5'),
  cut(
    stroke:
        'M1.75 12.7 A2.55 2.55 0 0 1 6.85 12.7 A2.55 2.55 0 0 1 1.75 12.7 Z '
        'M9.15 12.7 A2.55 2.55 0 0 1 14.25 12.7 A2.55 2.55 0 0 1 9.15 12.7 Z M5.6 10.5 L13 0.6 '
        'M10.4 10.5 L3 0.6',
  ),
  paste(stroke: 'M5.5 0.5 H10.5 V3.5 H5.5 Z M5 2 H2 V15.5 H14 V2 H11 M5 7.5 H11 M5 10.5 H11'),
  rename(stroke: 'M0.5 4.5 H15.5 V11.5 H0.5 Z M8.5 0.5 V15.5 M6 0.5 H11 M6 15.5 H11'),
  edit(stroke: 'M1 15 L2 11 L12 0.9 L15.1 4 L5 14 Z M10 3 L13 6'),
  undo(stroke: 'M6.5 1.25 L1.25 6.5 L6.5 11.75 M1.5 6.5 H9 Q15 6.5 15 14'),
  redo(stroke: 'M9.5 1.25 L14.75 6.5 L9.5 11.75 M14.5 6.5 H7 Q1 6.5 1 14'),
  share(stroke: 'M6 2.5 H0.5 V15.5 H13.5 V10 M9 0.7 H15.3 V7 M6 10 L15 0.9'),
  list(stroke: 'M0.5 3.5 H3 M5 3.5 H15.5 M0.5 8 H3 M5 8 H15.5 M0.5 12.5 H3 M5 12.5 H15.5'),
  tiles(
    stroke:
        'M1.5 1.5 H6.5 V6.5 H1.5 Z M1.5 9.5 H6.5 V14.5 H1.5 Z M9.5 1.5 H14.5 V6.5 H9.5 Z '
        'M9.5 9.5 H14.5 V14.5 H9.5 Z',
  ),
  details(
    stroke:
        'M0.5 3.5 H3 M5 3.5 H15.5 M10 3 V4 M0.5 8 H3 M5 8 H15.5 M10 7.5 V8.5 M0.5 12.5 H3 '
        'M5 12.5 H15.5 M10 12 V13',
  ),
  preview(stroke: 'M0.5 2.5 H15.5 V13.5 H0.5 Z M10.5 3 V13 M2 5.5 H8.5 M2 8.5 H8.5'),
  picture(
    stroke:
        'M0.5 1.5 H15.5 V14.5 H0.5 Z M3.3 5.5 A1.7 1.7 0 0 1 6.7 5.5 A1.7 1.7 0 0 1 3.3 5.5 Z '
        'M0.5 13 L5 9 L8 11 L12 6.5 L15.5 10',
  ),
  print(stroke: 'M3.5 9.5 H12.5 V15.5 H3.5 Z M3.5 12.5 H0.5 V5.5 H15.5 V12.5 H12.5 M3.5 5.5 V0.5 H12.5 V5.5'),
  info(
    stroke: 'M0.7 8 A7.3 7.3 0 0 1 15.3 8 A7.3 7.3 0 0 1 0.7 8 Z M8 7 V12.5',
    fill: 'M7.15 4.5 A0.85 0.85 0 0 1 8.85 4.5 A0.85 0.85 0 0 1 7.15 4.5 Z',
  ),
  warning(
    stroke: 'M8 0.9 L15.5 14.6 H0.5 Z M8 5.6 V9.7',
    fill: 'M7.23 12.1 A0.77 0.77 0 0 1 8.77 12.1 A0.77 0.77 0 0 1 7.23 12.1 Z',
  ),
  success(stroke: 'M0.65 8 A7.35 7.35 0 0 1 15.35 8 A7.35 7.35 0 0 1 0.65 8 Z M4 8 L6.7 10.8 L12.1 5.3'),
  error(
    stroke:
        'M0.65 8 A7.35 7.35 0 0 1 15.35 8 A7.35 7.35 0 0 1 0.65 8 Z M5.3 5.3 L10.7 10.7 '
        'M10.7 5.3 L5.3 10.7',
  ),
  help(
    stroke:
        'M0.7 8 A7.3 7.3 0 0 1 15.3 8 A7.3 7.3 0 0 1 0.7 8 Z M5.8 6 A2.2 2.2 0 1 1 5.9077 6.6798 '
        'M10 6.6 L8 9 M8 9 V10',
    fill: 'M7.3 12 A0.7 0.7 0 0 1 8.7 12 A0.7 0.7 0 0 1 7.3 12 Z',
  ),
  globe(
    stroke:
        'M0.6 8 A7.4 7.4 0 0 1 15.4 8 A7.4 7.4 0 0 1 0.6 8 Z '
        'M4.5 8 A3.5 7.4 0 0 1 11.5 8 A3.5 7.4 0 0 1 4.5 8 Z M0.5 8 H15.5 M2 4.5 H14 M2 11.5 H14',
  ),
  mail(stroke: 'M0.5 2.5 H15.5 V13.5 H0.5 Z M1 3 L8 9 L15 3'),
  keyboard(
    stroke:
        'M0.5 3.5 H15.5 V12.5 H0.5 Z M2 5.5 H3.5 M4.6 5.5 H6.1 M7.2 5.5 H8.7 M9.8 5.5 H11.3 '
        'M12.4 5.5 H13.9 M2 8 H3.5 M4.6 8 H6.1 M7.2 8 H8.7 M9.8 8 H11.3 M12.4 8 H13.9 M4 10.5 H12',
  ),
  bluetooth(stroke: 'M3 3.5 L12.5 12 L8.5 15.5 V0.5 L12.5 4 L3 12.5'),
  airplane(stroke: 'M7 6 V2 L8 0.5 L9 2 V6 L15.5 10 V11 L9 9.5 V13 L11 15 L8 14.5 L5 15 L7 13 V9.5 L0.5 11 V10 Z'),
  moon(stroke: 'M6 1.4 A7.1 7.1 0 0 0 14.7 10.5 A7.1 7.1 0 1 1 6 1.4'),
  sun(
    stroke:
        'M4 8 A4 4 0 0 1 12 8 A4 4 0 0 1 4 8 Z M8 0 V2 M13.6569 2.3431 L12.2426 3.7574 M16 8 H14 '
        'M13.6569 13.6569 L12.2426 12.2426 M8 16 V14 M2.3431 13.6569 L3.7574 12.2426 M0 8 H2 '
        'M2.3431 2.3431 L3.7574 3.7574',
  ),
  phone(stroke: 'M4 0.5 H12 V15.5 H4 Z M6 13.5 H10'),
  gamepad(
    stroke: 'M5 3.5 H11 Q14 1.5 15.5 12 Q15 15 11 11 H5 Q1 15 0.5 12 Q2 1.5 5 3.5 M4.5 5 V9 M2.5 7 H6.5',
    fill:
        'M9.7 8 A0.8 0.8 0 0 1 11.3 8 A0.8 0.8 0 0 1 9.7 8 Z '
        'M11.7 6 A0.8 0.8 0 0 1 13.3 6 A0.8 0.8 0 0 1 11.7 6 Z',
  ),
  accessibility(
    stroke:
        'M6.2 2.5 A1.8 1.8 0 0 1 9.8 2.5 A1.8 1.8 0 0 1 6.2 2.5 Z M1 5 L8 6 L15 5 M8 6 V10 '
        'M4 15.5 L8 10 L12 15.5',
  ),
  palette(
    stroke: 'M8 0.75 C-1 0.75 -2 13 7 15 C12 16 7 10 12 10 C18 10 16 0.75 8 0.75',
    fill:
        'M3 6 A1 1 0 0 1 5 6 A1 1 0 0 1 3 6 Z M6.5 4 A1 1 0 0 1 8.5 4 A1 1 0 0 1 6.5 4 Z '
        'M10.5 5 A1 1 0 0 1 12.5 5 A1 1 0 0 1 10.5 5 Z M3 9.5 A1 1 0 0 1 5 9.5 A1 1 0 0 1 3 9.5 Z',
  ),
  update(
    stroke:
        'M1.2533 7.788 A6.75 6.75 0 0 1 13.201 3.6974 M8 3.5 H13.5 V0.1 '
        'M14.7467 8.212 A6.75 6.75 0 0 1 2.799 12.3026 M8 12.5 H2.5 V15.9',
  ),
  language(stroke: 'M7.5 15 L11 6 L14.5 15 M9 12 H13 M5 0 V3 M0 3.5 H10 M8 4 Q7 10 1 13 M2 5 Q3 9 7 11'),
  drive(stroke: 'M0.5 10.5 L3.5 3.5 H12.5 L15.5 10.5 M0.5 10.5 H15.5 V13.5 H0.5 Z M11 12 H14'),
  terminal(stroke: 'M0.5 2.5 H15.5 V13.5 H0.5 Z M3 5.5 L6 8 L3 10.5 M7 10.5 H12'),
  calculator(
    stroke: 'M2.5 0.5 H13.5 V15.5 H2.5 Z M4.5 2.5 H11.5 V5.5 H4.5 Z',
    fill:
        'M4.3 8 A0.7 0.7 0 0 1 5.7 8 A0.7 0.7 0 0 1 4.3 8 Z '
        'M4.3 10.5 A0.7 0.7 0 0 1 5.7 10.5 A0.7 0.7 0 0 1 4.3 10.5 Z '
        'M4.3 13 A0.7 0.7 0 0 1 5.7 13 A0.7 0.7 0 0 1 4.3 13 Z '
        'M7.3 8 A0.7 0.7 0 0 1 8.7 8 A0.7 0.7 0 0 1 7.3 8 Z '
        'M7.3 10.5 A0.7 0.7 0 0 1 8.7 10.5 A0.7 0.7 0 0 1 7.3 10.5 Z '
        'M7.3 13 A0.7 0.7 0 0 1 8.7 13 A0.7 0.7 0 0 1 7.3 13 Z '
        'M10.3 8 A0.7 0.7 0 0 1 11.7 8 A0.7 0.7 0 0 1 10.3 8 Z '
        'M10.3 10.5 A0.7 0.7 0 0 1 11.7 10.5 A0.7 0.7 0 0 1 10.3 10.5 Z '
        'M10.3 13 A0.7 0.7 0 0 1 11.7 13 A0.7 0.7 0 0 1 10.3 13 Z',
  ),
  graph(stroke: 'M0.5 1.5 H15.5 V14.5 H0.5 Z M1 10 L4 9 L6 4 L9 12 L12 7 H15'),
  play(stroke: 'M3 1 L14 8 L3 15 Z'),
  pause(fill: 'M4 1 H6 V15 H4 Z M10 1 H12 V15 H10 Z'),
  stop(fill: 'M2 2 H14 V14 H2 Z'),
  favorite(stroke: 'M8 0.75 L10.3 5.5 L15.3 6.2 L11.6 10 L12.6 15 L8 12.5 L3.4 15 L4.4 10 L0.7 6.2 L5.7 5.5 Z'),
  recent(stroke: 'M1 8 A7 7 0 0 1 15 8 A7 7 0 0 1 1 8 Z M8 3 V8.2 L11.3 10.4'),
  laptop(stroke: 'M2.5 2.5 H13.5 V11.5 H2.5 Z M2.5 11.5 L0.5 13.5 H15.5 L13.5 11.5'),
  devices(
    stroke:
        'M0.5 1.5 H5.5 V14.5 H0.5 Z M1.9 4.5 A1.1 1.1 0 0 1 4.1 4.5 A1.1 1.1 0 0 1 1.9 4.5 Z '
        'M1.4 11 A1.6 1.6 0 0 1 4.6 11 A1.6 1.6 0 0 1 1.4 11 Z M7.5 8.5 H15.5 V14.5 H7.5 Z M9 10.5 H10 '
        'M11 10.5 H12 M13 10.5 H14 M10 12.5 H13 M10.5 1.5 H13.5 V6.5 H10.5 Z M12 1.5 V3.5',
  ),
  personalize(
    stroke:
        'M4 10.5 H0.5 V0.5 H15.5 V10.5 H9 M8 11.5 V13.5 M6 13.5 H12.5 '
        'M4.7 9.7 L11.8 3 L13.5 4.7 L6.5 11.4 Z',
    fill: 'M4.7 11.5 C1 11.5 3 13 0.5 15.2 Q5 15.5 5 12.4 Z',
  ),
  apps(
    stroke:
        'M0.5 1.5 H3.5 V4.5 H0.5 Z M5.5 2.5 H15.5 M5.5 4.5 H12 M0.5 6.5 H3.5 V9.5 H0.5 Z '
        'M5.5 7.5 H15.5 M5.5 9.5 H12 M0.5 11.5 H3.5 V14.5 H0.5 Z M5.5 12.5 H15.5 M5.5 14.5 H12',
  ),
  timeLanguage(
    stroke:
        'M0.7 5.5 A4.8 4.8 0 0 1 10.3 5.5 A4.8 4.8 0 0 1 0.7 5.5 Z M5.5 2 V5.5 H8 '
        'M8.4 15.6 L12 6.5 L15.5 15.6 M9.5 12.5 H14.5',
  ),
  gaming(
    stroke:
        'M0.6 8 A7.4 7.4 0 0 1 15.4 8 A7.4 7.4 0 0 1 0.6 8 Z '
        'M2.5 13 Q5.5 5 12.6 2.4 M13.5 13 Q10.5 5 3.4 2.4',
  ),
  easeOfAccess(
    stroke:
        'M2.7605 12.3345 A6.8 6.8 0 0 1 1.2837 9.0638 M1.2 8 A6.8 6.8 0 0 1 2.147 4.5385 '
        'M2.7605 3.6655 A6.8 6.8 0 0 1 5.6966 1.602 M6.7258 1.3204 A6.8 6.8 0 0 1 10.3034 1.602 '
        'M11.2759 2.0411 A6.8 6.8 0 0 1 13.853 4.5385 M14.3225 5.4968 A6.8 6.8 0 0 1 14.7163 9.0638 '
        'M14.4672 10.1013 A6.8 6.8 0 0 1 12.4969 13.1008 M10 12.5 H13 V9.5 M12.5 12.1 L7.5 7.1 '
        'M7.5 7.5 V12',
    fill: 'M6.6 4 A0.9 0.9 0 0 1 8.4 4 A0.9 0.9 0 0 1 6.6 4 Z',
  ),
  tablet(
    stroke: 'M0.5 2.5 H15.5 V13.5 H0.5 Z M2.5 3 V13',
    fill: 'M13.45 8 A0.55 0.55 0 0 1 14.55 8 A0.55 0.55 0 0 1 13.45 8 Z',
  ),
  mouse(stroke: 'M3.5 5 A4.5 4.5 0 0 1 12.5 5 V11 A4.5 4.5 0 0 1 3.5 11 Z M8 3 V6 M3.5 7.5 H12.5'),
  pointer(stroke: 'M2 0.8 L13 9.5 H8 L10.5 14.5 L8.3 15.5 L5.7 10.5 L2 14 Z'),
  microphone(
    stroke:
        'M5.5 3 A2.5 2.5 0 0 1 10.5 3 V7 A2.5 2.5 0 0 1 5.5 7 Z M13.5 7 A5.5 5.5 0 0 1 2.5 7 '
        'M8 12.5 V15.5 M4.5 15.5 H11.5',
  ),
  camera(
    stroke:
        'M0.5 4.5 H4 L5.5 2.5 H10.5 L12 4.5 H15.5 V13.5 H0.5 Z '
        'M5 8.5 A3 3 0 0 1 11 8.5 A3 3 0 0 1 5 8.5 Z',
    fill: 'M12.95 6.5 A0.65 0.65 0 0 1 14.25 6.5 A0.65 0.65 0 0 1 12.95 6.5 Z',
  ),
  projection(
    stroke:
        'M0.5 8 V1.5 H15.5 V12.5 H8.5 M0.5 13.5 A1.5 1.5 0 0 1 2 15 M0.5 11 A4 4 0 0 1 4.5 15 '
        'M0.5 8.5 A6.5 6.5 0 0 1 7 15',
  ),
  remote(
    stroke:
        'M0.5 1.5 H15.5 V12.5 H0.5 Z M4.5 14.5 H11.5 M5.5 3 L3 5.5 L5.5 8 M3 5.5 H10 '
        'M10.5 6 L13 8.5 L10.5 11 M13 8.5 H6',
  ),
  link(stroke: '$_plugs M5.1716 10.8284 L10.8284 5.1716'),
  unplug(stroke: '$_plugs M3.7574 3.7574 L12.2426 12.2426'),
  expand(stroke: 'M15.5 6.5 V0.5 H9.5 M9.5 6.5 L15.5 0.5 M0.5 9.5 V15.5 H6.5 M6.5 9.5 L0.5 15.5'),
  contract(stroke: 'M9.5 0.5 V6.5 H15.5 M9.5 6.5 L15.5 0.5 M6.5 15.5 V9.5 H0.5 M6.5 9.5 L0.5 15.5'),
  brightness(
    stroke:
        'M4 8 A4 4 0 0 1 12 8 A4 4 0 0 1 4 8 Z M8 0 V2.5 M13.6569 2.3431 L11.8891 4.1109 M16 8 H13.5 '
        'M13.6569 13.6569 L11.8891 11.8891 M8 16 V13.5 M2.3431 13.6569 L4.1109 11.8891 M0 8 H2.5 '
        'M2.3431 2.3431 L4.1109 4.1109',
    fill: 'M8 8 L8 12 A4 4 0 0 1 8 4 Z',
  ),
  zoomIn(
    stroke:
        'M0.7 6.5 A5.8 5.8 0 0 1 12.3 6.5 A5.8 5.8 0 0 1 0.7 6.5 Z M10.5 10.5 L15.5 15.5 M3.5 6.5 H9.5 '
        'M6.5 3.5 V9.5',
  ),
  zoomOut(stroke: 'M0.7 6.5 A5.8 5.8 0 0 1 12.3 6.5 A5.8 5.8 0 0 1 0.7 6.5 Z M10.5 10.5 L15.5 15.5 M3.5 6.5 H9.5'),
  rotate(
    stroke:
        'M0.5 7.5 H8.5 V15.5 H0.5 Z M3.4743 3.0692 A6.7 6.7 0 0 1 13.794 11.6065 '
        'M10.5 8 L14.3 11 L15.5 6',
  ),
  save(
    stroke:
        'M0.5 0.5 H12 L15.5 4 V15.5 H0.5 Z M3.5 8.5 H12.5 V15.5 H3.5 Z M3.5 0.5 H10.5 V5.5 H3.5 Z '
        'M8.5 1 V5',
  ),
  saveAs(
    stroke:
        'M6 15.5 H0.5 V0.5 H12 L15.5 4 V5 M7.5 15.5 L8.2 12.7 L13.5 7.4 L15.5 9.5 L10.1 15 Z '
        'M3.5 15 V8.5 H9 M3.5 0.5 H10.5 V5.5 H3.5 Z M8.5 1 V5',
  ),
  trash(
    stroke:
        'M2.5 3.5 L3.5 15.5 H12.5 L13.5 3.5 M1 3.5 H15 M5.5 0.5 H10.5 V3.5 H5.5 Z M6.5 6 V13 '
        'M9.5 6 V13',
  ),
  desktop(stroke: 'M0.5 2.5 H15.5 V13.5 H0.5 Z M0.5 11.5 H15.5', fill: 'M2 4 H4 V6 H2 Z M2 7.5 H4 V9.5 H2 Z'),
  sliders(
    stroke:
        'M2.5 0 V8.5 M2.5 11.5 V16 M1 10 A1.5 1.5 0 0 1 4 10 A1.5 1.5 0 0 1 1 10 Z M8.5 0 V3.5 '
        'M8.5 6.5 V16 M7 5 A1.5 1.5 0 0 1 10 5 A1.5 1.5 0 0 1 7 5 Z M14.5 0 V6.5 M14.5 9.5 V16 '
        'M13 8 A1.5 1.5 0 0 1 16 8 A1.5 1.5 0 0 1 13 8 Z',
  ),
  headset(stroke: 'M1.5 8 A6.5 6.5 0 0 1 14.5 8 M1.5 8 H4.5 V13.5 H1.5 Z M11.5 8 H14.5 V13.5 H11.5 Z M8 15.5 H13'),
  speaker(
    stroke:
        'M2.5 0.5 H13.5 V15.5 H2.5 Z M6.5 4 A1.5 1.5 0 0 1 9.5 4 A1.5 1.5 0 0 1 6.5 4 Z '
        'M4.7 10.5 A3.3 3.3 0 0 1 11.3 10.5 A3.3 3.3 0 0 1 4.7 10.5 Z',
    fill: 'M6.7 10.5 A1.3 1.3 0 0 1 9.3 10.5 A1.3 1.3 0 0 1 6.7 10.5 Z',
  ),
  panorama(
    stroke:
        'M0.5 3.5 H15.5 V12.5 H0.5 Z M1 11 L5 7 L9 11 L12 8 L15 11 '
        'M8.5 6 A1 1 0 0 1 10.5 6 A1 1 0 0 1 8.5 6 Z',
  );

  static const _plugs =
      'M6.16152237 13.93969696 A2.9 2.9 0 0 1 2.06030304 9.83847763 M2.06030304 9.83847763 L4.5352 7.3636 L5.5251 8.3536 '
      'M6.16152237 13.93969696 L8.6364 11.4648 L7.6464 10.4749 M9.83847763 2.06030304 A2.9 2.9 0 0 1 13.93969696 6.16152237 '
      'M13.93969696 6.16152237 L11.4648 8.6364 L10.4749 7.6464 M9.83847763 2.06030304 L7.3636 4.5352 L8.3536 5.5251';

  const WinSymbol({this._stroke, this._fill});
  final String? _stroke, _fill;
}

/// 平台无关的 Windows 线性图标。默认继承所在行的图标色或文字前景。
class const WinIcon(
  final WinSymbol symbol, {
  super.key,
  final double size = 16,
  final Color? color,
  final String? semanticLabel,
}) extends StatelessWidget {
  /// 显式颜色优先。菜单可单独指定图标色，普通命令则随所在行的前景和禁用状态。
  Color effectiveColor(BuildContext context) {
    if (color != null) return color!;
    final scope = Div.maybeOf(context);
    return scope?.getVar<Color>(WinIcon) ?? scope?.textStyle.color ?? const .new(0xff161616);
  }

  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(size: .square(size), painter: _SymbolPainter(symbol, effectiveColor(context)));
    return semanticLabel == null
        ? icon
        : Div(
            semantics: .new(image: true, label: semanticLabel),
            child: icon,
          );
  }
}

/// 坐标正好落在半像素上的水平和垂直笔画在 100% 缩放时保持锐利。
class const _SymbolPainter(final WinSymbol symbol, final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    if (d <= 0) return;
    canvas.translate((size.width - d) / 2, (size.height - d) / 2);
    canvas.scale(d / 16);
    final brush = Paint()..color = color;
    if (symbol._fill case final fill?) canvas.drawPath(IconPath.parse(fill), brush);
    if (symbol._stroke case final stroke?) {
      brush
        ..strokeWidth = d < 14 ? 1.2 : 1
        ..strokeJoin = .round
        ..style = .stroke;
      canvas.drawPath(IconPath.parse(stroke), brush);
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter old) => symbol != old.symbol || color != old.color;
}
