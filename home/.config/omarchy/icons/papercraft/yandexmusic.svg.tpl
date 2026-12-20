<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 256 256">
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M139 42H142L159 78 173 54 176 55 173 86 196 75 198 77 183 99 212 105 212 109 188 114 214 135 214 138 183 127 205 168 202 171 174 138 181 195 177 198 159 141 128 214H123L139 136 58 181 55 176 123 120 42 112 43 107 121 100 64 68 67 65 130 86 99 45 103 45 144 78Z"/>
  </defs>
  <g transform="translate(128 128) scale(1.2) translate(-128 -128)">
    <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 4)"/>
    <use href="#logo" fill="url(#main)"/>
  </g>
</svg>