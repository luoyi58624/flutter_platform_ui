part of 'index.dart';

/// 原创矢量图层。车架和鹈鹕共用 400 × 400 坐标，旋转部件单独裁成正方形。
abstract final class _RideArt {
  static const pelican = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400">
  <defs>
    <linearGradient id="feathers" x2=".26" y2="1">
      <stop stop-color="#FFFEF0"/><stop offset=".56" stop-color="#FFF4DA"/><stop offset="1" stop-color="#B6D2D0"/>
    </linearGradient>
    <linearGradient id="wing" x2=".25" y2="1">
      <stop stop-color="#FFF9E7"/><stop offset="1" stop-color="#99C4CA"/>
    </linearGradient>
    <linearGradient id="pouch" x2=".6" y2="1">
      <stop stop-color="#FFDA7D"/><stop offset="1" stop-color="#EF865D"/>
    </linearGradient>
  </defs>
  <g stroke="#263F49" stroke-width="3.8" stroke-linejoin="round" stroke-linecap="round">
    <path d="M130 150Q110 152 82 137Q85 157 108 167L89 169Q95 181 127 180Z" fill="#A0C8CD"/>
    <path d="M90 146q13 9 24 12m-15 13 17 1" fill="none" stroke="#F7F7E4" stroke-width="2.2"/>
    <!-- 短尾、圆身和向前的 S 形长颈。 -->
    <path d="M116 149Q129 137 151 143C170 148 190 156 199 140C206 127 196 112 197 96
             C195 83 201 70 213 65C224 59 247 63 255 74C264 85 261 96 251 105
             C244 115 252 135 251 146C251 170 228 183 205 184C185 183 168 181 151 185
             C132 189 113 179 110 165Q108 155 116 149Z" fill="url(#feathers)"/>
    <path d="M123 168q18 13 38 4m65-66q-5 14 2 29" fill="none" stroke="#A0BFC4" stroke-width="2.6"/>
    <path d="M218 64q-7-8-19-8m17 10q-14-3-20 1" fill="none" stroke-width="2.8"/>
    <!-- 喉囊比上喙深，末端留一个向下钩的轮廓。 -->
    <path d="M241 94Q269 96 293 98L339 102Q339 110 326 112Q311 116 292 123
             Q257 136 242 119Q233 110 241 94Z" fill="url(#pouch)"/>
    <path d="M241 91Q250 85 268 88L328 93Q348 95 348 102Q347 109 338 110L337 105
             L261 104Q247 105 238 100Q235 96 241 91Z" fill="#F7AE56"/>
    <path d="M251 93Q275 93 290 96L331 99m-75 16q10 7 23 4" fill="none" stroke="#FFE7A4" stroke-width="2.4"/>
    <path d="M252 97h4" fill="none" stroke="#A75D42" stroke-width="2.4"/>
    <path d="M210 83q5-8 15-8" fill="none" stroke="#63777A" stroke-width="2.2"/>
    <ellipse cx="224" cy="85" rx="5.3" ry="6.4" fill="#203B44" stroke="none"/>
    <circle cx="225.5" cy="83" r="1.8" fill="#FFFDF1" stroke="none"/>
    <ellipse cx="218" cy="99" rx="7.5" ry="3.5" fill="#F7B192" stroke="none"/>
    <!-- 海风吹起的领巾；前伸的翅尖搭在车把上。 -->
    <path d="M207 136q-14-4-29-14l4 11-11 3q13 8 32 7m-1-6q25 9 48-1l1 9q-17 12-48 0Z"
          fill="#F17961" stroke-width="3.1"/>
    <path d="M212 143q16 5 32-1" fill="none" stroke="#FFD39F" stroke-width="1.8"/>
    <path d="M148 159Q161 143 184 146C208 147 225 157 249 155L274 151Q287 148 287 153
             Q287 159 273 163Q260 173 238 173L206 174Q188 186 163 181Q148 176 148 159Z" fill="url(#wing)"/>
    <path d="M165 160q11 11 28 10m20-10q10 6 23 5m12-4q13 1 25-5m-111 17q8 4 20 3"
          fill="none" stroke="#719DA7" stroke-width="2.2"/>
  </g>
</svg>''';

  static const frame = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400">
  <defs><linearGradient id="paint" x2=".3" y2="1"><stop stop-color="#FF9470"/>
    <stop offset="1" stop-color="#E95249"/></linearGradient></defs>
  <g fill="none" stroke-linecap="round" stroke-linejoin="round">
    <path d="M88 254L170 240Q187 238 194 255Q199 280 177 282L88 270Q76 268 78 261Q79 255 88 254Z"
          stroke="#263F49" stroke-width="3.5"/>
    <path d="M88 254L170 240Q187 238 194 255Q199 280 177 282L88 270"
          stroke="#E5B77E" stroke-width="1.4" stroke-dasharray="1 4"/>
    <path d="M151 194l-6-16m120 15-6-25q-3-10 8-12l22-3" stroke="#243D49" stroke-width="8"/>
    <path d="M150 191l-4-11m115-8q-3-8 7-10l17-3" stroke="#A1BEC2" stroke-width="2.4"/>
    <path d="M136 176q9-1 17 1l12 1q7 0 7 4t-7 4l-31 1q-8 0-6-5 2-5 8-6Z"
          fill="#344751" stroke="#243D49" stroke-width="3"/>
    <path d="M132 181q12-4 33 0m114-26 11-2" stroke="#F4B875" stroke-width="3"/>
    <path d="M88 261L152 193L174 261Z M152 193Q201 195 264 187L174 261 M264 187Q273 219 305 261"
          stroke="#263F49" stroke-width="13"/>
    <path d="M88 261L152 193L174 261Z M152 193Q201 195 264 187L174 261 M264 187Q273 219 305 261"
          stroke="url(#paint)" stroke-width="8"/>
    <path d="M159 192q49 1 90-5m-71 68 57-47m36-8q9 24 25 43" stroke="#FFC19B" stroke-width="1.8"/>
    <path d="M158 204l4 11m26 32 6-6m51-42 5-4" stroke="#FFF2C7" stroke-width="3"/>
    <path d="M281 208q10-6 21 0v7q-12 5-20-1Z" fill="#FFD783" stroke="#263F49" stroke-width="3"/>
    <path d="M299 209v5" stroke="#FFF5BA" stroke-width="2.5"/>
    <circle cx="88" cy="261" r="5.7" fill="#E7B679" stroke="#263F49" stroke-width="2.5"/>
    <circle cx="305" cy="261" r="5.7" fill="#E7B679" stroke="#263F49" stroke-width="2.5"/>
  </g>
</svg>''';

  static const wheel = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 102 102">
  <circle cx="51" cy="51" r="46.5" fill="#24414E" fill-opacity=".08" stroke="#1E3644" stroke-width="8"/>
  <circle cx="51" cy="51" r="48" fill="none" stroke="#557382" stroke-width="1.6" stroke-dasharray="2 3.4"/>
  <circle cx="51" cy="51" r="42.2" fill="none" stroke="#F5EBCB" stroke-width="3.2"/>
  <circle cx="51" cy="51" r="39.5" fill="none" stroke="#526D76" stroke-width="1.2"/>
  <g stroke-width="1.4" stroke-linecap="round">
    <path d="M51 11v80M11 51h80M23 23l56 56m0-56L23 79" stroke="#526D76"/>
    <path d="M35.6 14.2l30.8 73.6M14.2 35.6l73.6 30.8m0-30.8L14.2 66.4m52.2-52.2L35.6 87.8"
          stroke="#F7F4E3" stroke-opacity=".9"/>
  </g>
  <path d="M83.5 29.9a38 38 0 0 1 4.3 9.3" fill="none" stroke="#EF9458" stroke-width="5" stroke-linecap="round"/>
  <path d="M13.3 62.2a39.3 39.3 0 0 1-1.6-7" fill="none" stroke="#FFF6CE" stroke-width="3" stroke-linecap="round"/>
  <circle cx="51" cy="51" r="9.5" fill="#36525D" stroke="#F6D597" stroke-width="2"/>
</svg>''';

  static const sprocket = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <circle cx="24" cy="24" r="21" fill="#274350" fill-opacity=".38" stroke="#263F49" stroke-width="3"/>
  <circle cx="24" cy="24" r="18" fill="none" stroke="#FFD184" stroke-width="2.2" stroke-dasharray="1.5 2.5"/>
  <path d="M24 8v32M8 24h32" stroke="#263F49" stroke-width="5" stroke-linecap="round"/>
  <path d="M24 9v30M9 24h30" stroke="#E7AE67" stroke-width="2.4" stroke-linecap="round"/>
  <circle cx="24" cy="24" r="5.8" fill="#FFF0B7" stroke="#263F49" stroke-width="2.7"/>
</svg>''';

  static const headlight = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 60">
  <defs><linearGradient id="beam" x2="1" y2="0"><stop stop-color="#FFDE90" stop-opacity=".62"/>
    <stop offset="1" stop-color="#FFDE90" stop-opacity="0"/></linearGradient></defs>
  <path d="M1 27 Q39 23 99 4V56Q35 38 1 33Z" fill="url(#beam)"/>
</svg>''';

  static final coastDay = _coast(night: false);
  static final coastNight = _coast(night: true);

  static String _coast({required bool night}) {
    final (hill, shore, water, ripple, dune, rock, tower, band) = night
        ? ('#565E83', '#394E71', '#30566D', '#A2C7CD', '#71817A', '#495E60', '#FFE0B1', '#CF846E')
        : ('#A1CDCB', '#7BB8B3', '#6AB8B7', '#F1F4D9', '#E0CD9C', '#8CAA9A', '#FFF2D0', '#DB775F');
    return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 220">
  <path d="M0 66Q50 47 96 77T194 107Q241 87 298 109T464 135Q529 105 594 112T725 102
           Q810 49 869 82T960 61V220H0Z" fill="$hill"/>
  <path d="M0 101Q74 76 121 108T216 121Q281 135 344 138L580 142Q654 99 715 104
           T813 106Q870 122 960 84V220H0Z" fill="$shore"/>
  <path d="M0 139Q180 134 336 146T648 143Q785 133 960 146V220H0Z" fill="$water"/>
  <g fill="none" stroke="$ripple" stroke-linecap="round" stroke-width="2.6" opacity=".66">
    <path d="M34 155h77m19 0h41m68 0h61m62 2h28m65-4h67m38 0h24m30 6h81m54-3h59m32 2h59
             M5 179h42m41 0h85m43-10h49m40 13h70m30-13h89m43 14h64m42-13h65m41 12h118m29-11h33"/>
  </g>
  <path d="M710 178l23-9 26-4 17-11 33 3 35 17 36 8Z" fill="$rock"/>
  <path d="M722 179l36-5m57-7 12 5m-44 5 22 1" fill="none" stroke="$dune" stroke-width="2.2" opacity=".6"/>
  ${night ? '<path d="M792 112l154-49v64l-154-10Z" fill="#FFDA91" opacity=".24"/>' : ''}
  <g stroke="#34485A" stroke-width="2.4" stroke-linejoin="round">
    <path d="M772 162l4-42h17l4 42Z" fill="$tower"/>
    <path d="M775 133h19l1 11h-21Z" fill="$band" stroke="none"/>
    <path d="M775 111h19v10h-19Z" fill="#FEE4AA"/>
    <path d="M772 111l12-10 13 10Z" fill="$band"/>
    <path d="M784 153v8m-1-45h3" stroke-linecap="round"/>
  </g>
  <path d="M0 192Q79 178 146 199T338 207Q435 202 512 195T685 201Q796 200 851 191T960 200V220H0Z"
        fill="$dune"/>
  <path d="M0 214q64-7 114-3m19-9 27 4m86 8h57m362-9 50 4m31-2 35-3m85-5 35-2"
        fill="none" stroke="$rock" stroke-width="2.2" stroke-linecap="round" opacity=".76"/>
</svg>''';
  }

  static const sun = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <circle cx="50" cy="50" r="48" fill="#FFF0C0" opacity=".32"/>
  <circle cx="50" cy="50" r="39" fill="#FFF0C0" opacity=".52"/>
  <circle cx="50" cy="50" r="29" fill="#FFE3A4"/>
  <circle cx="50" cy="50" r="28" fill="#FFF2C9"/>
</svg>''';

  static const moon = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <circle cx="50" cy="50" r="44" fill="#FDE0A9" opacity=".08"/>
  <circle cx="50" cy="50" r="36" fill="#FDE0A9" opacity=".1"/>
  <path d="M65 26A27 27 0 1 0 76 58A24 24 0 0 1 65 26Z" fill="#FFEDBD"/>
  <path d="M34 55q2 9 11 12" fill="none" stroke="#EDCC96" stroke-width="1.7" stroke-linecap="round"/>
  <path d="M76 22v12m-6-6h12m-1 15h6m-3-3v6" stroke="#F9DDAB" stroke-width="1.6" stroke-linecap="round"/>
</svg>''';

  static const clouds = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 144 44">
  <path d="M4 32q7-12 20-10 2-13 17-13 13 0 18 13 13-6 22 8h27"
        fill="#FFFFEF" fill-opacity=".5" stroke="#FFFFEF" stroke-opacity=".9" stroke-width="2.8" stroke-linecap="round"/>
  <path d="M23 40h50m26-21h29m6 0h6" fill="none" stroke="#FFFFEF" stroke-opacity=".74"
        stroke-width="2.5" stroke-linecap="round"/>
</svg>''';

  static const stars = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 144 74">
  <path d="M38 18v14m-7-7h14m70 5v12m-6-6h12m-53 12v9m-4.5-4.5h9"
        fill="none" stroke="#FFE2AF" stroke-width="1.8" stroke-linecap="round"/>
  <g fill="#FFE2AF" opacity=".78"><circle cx="13" cy="46" r="1.5"/><circle cx="78" cy="12" r="1.8"/>
    <circle cx="102" cy="62" r="1.4"/><circle cx="136" cy="11" r="1.5"/></g>
</svg>''';

  static const _stroke =
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" '
      'stroke-linecap="round" stroke-linejoin="round">';
  static const back = '$_stroke<path d="M19 12H5m6 6-6-6 6-6"/></svg>';
  static const play = '$_stroke<path d="M8 5.5 19 12 8 18.5Z" fill="currentColor"/></svg>';
  static const pause = '$_stroke<path d="M9 5v14m6-14v14" stroke-width="3"/></svg>';
  static const reset = '$_stroke<path d="M4 10a8 8 0 1 1 1 7M4 4v6h6"/></svg>';
  static const sunSmall =
      '$_stroke<circle cx="12" cy="12" r="4.2"/>'
      '<path d="M12 2v2m0 16v2m10-10h-2M4 12H2m17-7-1.4 1.4M6.4 17.6 5 19m14 0-1.4-1.4M6.4 6.4 5 5"/></svg>';
  static const moonSmall = '$_stroke<path d="M19.7 15.8A8 8 0 0 1 8.2 4.3a8.6 8.6 0 1 0 11.5 11.5Z"/></svg>';
}
