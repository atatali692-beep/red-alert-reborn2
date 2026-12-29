import { useState } from 'react';

export function IsometricDiagram() {
  const [tileMode, setTileMode] = useState<'ra2' | 'godot'>('godot');
  const [elevation, setElevation] = useState<number>(1);

  const label = tileMode === 'ra2' ? 'Classic RA2 Cell (60 × 30 px)' : 'Godot 4 Cell (128 × 64 px)';
  const elevStep = tileMode === 'ra2' ? 15 : 32;
  const elevOffsetVisual = elevation * 18;

  return (
    <figure className="bg-white border border-[#E4E0D8] p-6 sm:p-8">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 pb-6 border-b border-[#E4E0D8]">
        <div>
          <p className="text-xs font-medium tracking-wider uppercase text-[#57534E]">
            Figure 1 · Coordinate Reference
          </p>
          <h3 className="font-serif text-xl text-[#1A1918] mt-1">
            Isometric Diamond Geometry & Elevation Offset
          </h3>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <div className="inline-flex bg-[#F7F5F0] p-1 border border-[#E4E0D8]" role="group" aria-label="Tile scale mode">
            <button
              type="button"
              onClick={() => setTileMode('ra2')}
              className={`px-3 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                tileMode === 'ra2'
                  ? 'bg-white text-[#1E3A8A] shadow-xs'
                  : 'text-[#57534E] hover:text-[#1A1918]'
              }`}
            >
              RA2 (60×30)
            </button>
            <button
              type="button"
              onClick={() => setTileMode('godot')}
              className={`px-3 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                tileMode === 'godot'
                  ? 'bg-white text-[#1E3A8A] shadow-xs'
                  : 'text-[#57534E] hover:text-[#1A1918]'
              }`}
            >
              Godot (128×64)
            </button>
          </div>

          <div className="inline-flex items-center gap-2 text-xs text-[#57534E]">
            <span>Tier:</span>
            <button
              type="button"
              onClick={() => setElevation((prev) => Math.max(0, prev - 1))}
              aria-label="Decrease elevation tier"
              className="w-7 h-7 border border-[#E4E0D8] bg-[#F7F5F0] text-[#1A1918] hover:border-[#1E3A8A] cursor-pointer"
            >
              -
            </button>
            <span className="font-mono tabular-nums w-4 text-center text-[#1A1918]">{elevation}</span>
            <button
              type="button"
              onClick={() => setElevation((prev) => Math.min(3, prev + 1))}
              aria-label="Increase elevation tier"
              className="w-7 h-7 border border-[#E4E0D8] bg-[#F7F5F0] text-[#1A1918] hover:border-[#1E3A8A] cursor-pointer"
            >
              +
            </button>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 pt-6 items-center">
        <div className="lg:col-span-7 bg-[#F7F5F0] border border-[#E4E0D8] p-4 flex items-center justify-center">
          <svg
            viewBox="0 0 460 260"
            className="w-full max-w-[460px] h-auto"
            role="img"
            aria-label={`Isometric 2:1 diamond cell diagram showing elevation tier ${elevation}`}
          >
            <defs>
              <pattern id="isoGrid" width="80" height="40" patternUnits="userSpaceOnUse">
                <path d="M40 0 L80 20 L40 40 L0 20 Z" fill="none" stroke="#DDD8CE" strokeWidth="1" />
              </pattern>
            </defs>
            <rect width="460" height="260" fill="url(#isoGrid)" opacity="0.65" />

            {/* Ground reference diamond */}
            <polygon
              points="230,150 320,195 230,240 140,195"
              fill="#E8E4DC"
              stroke="#A8A29E"
              strokeWidth="1.2"
              strokeDasharray="4 3"
            />
            <text x="230" y="252" textAnchor="middle" className="fill-[#57534E] text-[10px]" style={{ fontFamily: 'IBM Plex Mono, monospace' }}>
              base ground (z = 0)
            </text>

            {/* Extruded cliff sides when elevated */}
            {elevation > 0 && (
              <>
                <polygon
                  points={`140,${195 - elevOffsetVisual} 230,${240 - elevOffsetVisual} 230,240 140,195`}
                  fill="#D6D0C4"
                  stroke="#9C9588"
                  strokeWidth="1"
                />
                <polygon
                  points={`320,${195 - elevOffsetVisual} 230,${240 - elevOffsetVisual} 230,240 320,195`}
                  fill="#C6BFB1"
                  stroke="#9C9588"
                  strokeWidth="1"
                />
              </>
            )}

            {/* Top elevated surface */}
            <polygon
              points={`230,${150 - elevOffsetVisual} 320,${195 - elevOffsetVisual} 230,${240 - elevOffsetVisual} 140,${195 - elevOffsetVisual}`}
              fill="#FFFFFF"
              stroke="#1E3A8A"
              strokeWidth="2"
            />

            {/* Axis guides */}
            <line x1="230" y1={150 - elevOffsetVisual} x2="230" y2={240 - elevOffsetVisual} stroke="#1E3A8A" strokeWidth="1" strokeDasharray="3 3" opacity="0.45" />
            <line x1="140" y1={195 - elevOffsetVisual} x2="320" y2={195 - elevOffsetVisual} stroke="#1E3A8A" strokeWidth="1" strokeDasharray="3 3" opacity="0.45" />

            {/* Dimension labels */}
            <text x="230" y={140 - elevOffsetVisual} textAnchor="middle" className="fill-[#1E3A8A] text-[11px] font-medium" style={{ fontFamily: 'IBM Plex Mono, monospace' }}>
              {tileMode === 'ra2' ? 'W = 60px · H = 30px' : 'W = 128px · H = 64px'}
            </text>

            {/* Elevation bracket */}
            {elevation > 0 && (
              <g>
                <line x1="336" y1="195" x2="336" y2={195 - elevOffsetVisual} stroke="#1A1918" strokeWidth="1.2" />
                <line x1="330" y1="195" x2="342" y2="195" stroke="#1A1918" strokeWidth="1.2" />
                <line x1="330" y1={195 - elevOffsetVisual} x2="342" y2={195 - elevOffsetVisual} stroke="#1A1918" strokeWidth="1.2" />
                <text x="348" y={199 - elevOffsetVisual / 2} className="fill-[#1A1918] text-[10px]" style={{ fontFamily: 'IBM Plex Mono, monospace' }}>
                  -{elevation * elevStep}px Y
                </text>
              </g>
            )}

            {/* Origin marker */}
            <circle cx="230" cy={195 - elevOffsetVisual} r="3.5" fill="#1E3A8A" />
            <text x="128" y={199 - elevOffsetVisual} textAnchor="end" className="fill-[#57534E] text-[10px]" style={{ fontFamily: 'IBM Plex Mono, monospace' }}>
              (x, y)
            </text>
          </svg>
        </div>

        <div className="lg:col-span-5 space-y-4">
          <p className="text-sm font-semibold text-[#1A1918]">{label}</p>
          <p className="text-sm leading-relaxed text-[#57534E]">
            Both the original Red Alert 2 engine and the proposed Godot 4 TileMapLayer stack use a strict 2:1 diamond projection. Doubling resolution to 128×64 pixels preserves identical grid ratios while remaining sharp on high-DPI Android displays.
          </p>
          <div className="bg-[#F7F5F0] border border-[#E4E0D8] p-4 font-mono text-xs leading-relaxed text-[#1A1918] tabular-nums">
            <div>screen_x = (cx - cy) * {tileMode === 'ra2' ? 30 : 64}</div>
            <div>screen_y = (cx + cy) * {tileMode === 'ra2' ? 15 : 32} - z * {elevStep}</div>
            <div className="text-[#57534E] mt-2">
              sort_key = (cx + cy) * 16 + layer_bias
            </div>
          </div>
          <p className="text-xs text-[#57534E]">
            Active preview offset: <span className="font-mono text-[#1A1918] tabular-nums">z = {elevation} (-{elevation * elevStep} px Y)</span>.
          </p>
        </div>
      </div>
    </figure>
  );
}
