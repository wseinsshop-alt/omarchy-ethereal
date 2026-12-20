<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 256 256">
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M77 41H117L114 61 66 109ZM156 41H196L193 61 145 109ZM72 109L120 62 111 113H141L112 142H106L105 149 57 197ZM151 109L199 62 184 149 136 197 145 142H118L147 113H150ZM64 197L112 150 101 215H62ZM144 197L192 150 181 215H141Z"/>
  </defs>
  <g transform="translate(128 128) scale(1.2) translate(-128 -128)">
    <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 4)"/>
    <use href="#logo" fill="url(#main)"/>
  </g>
</svg>