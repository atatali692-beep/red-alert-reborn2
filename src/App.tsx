import { useEffect, useMemo, useState } from 'react';
import { Check, Copy, Download, Search } from 'lucide-react';
import { IsometricDiagram } from './components/IsometricDiagram';
import {
  CI_WORKFLOW_SNIPPET,
  CORE_MANAGERS,
  EVIDENCE_LABELS,
  FILE_FORMATS,
  FULL_REPORT_MARKDOWN,
  GAMEPLAY_SYSTEMS,
  OPEN_SOURCE_REFS,
  PHASE_ZERO_AUDIT,
  ROADMAP_ROWS,
  type EvidenceType,
} from './data/researchData';

type FilterOption = 'ALL' | EvidenceType;

export default function App() {
  const [scrollProgress, setScrollProgress] = useState(0);
  const [activeFormatId, setActiveFormatId] = useState<string>(FILE_FORMATS[0].id);
  const [evidenceFilter, setEvidenceFilter] = useState<FilterOption>('ALL');
  const [query, setQuery] = useState('');
  const [copiedCi, setCopiedCi] = useState(false);

  useEffect(() => {
    const onScroll = () => {
      const total = document.documentElement.scrollHeight - window.innerHeight;
      if (total <= 0) {
        setScrollProgress(0);
        return;
      }
      setScrollProgress(Math.min(100, Math.max(0, (window.scrollY / total) * 100)));
    };
    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();
    return () => window.removeEventListener('scroll', onScroll);
  }, []);

  const filteredFormats = useMemo(() => {
    const q = query.trim().toLowerCase();
    return FILE_FORMATS.filter((f) => {
      const matchEvidence = evidenceFilter === 'ALL' || f.evidence === evidenceFilter;
      const matchQuery =
        !q ||
        f.name.toLowerCase().includes(q) ||
        f.extensions.toLowerCase().includes(q) ||
        f.purpose.toLowerCase().includes(q) ||
        f.internalStructure.toLowerCase().includes(q);
      return matchEvidence && matchQuery;
    });
  }, [evidenceFilter, query]);

  const activeFormat = useMemo(() => {
    return (
      filteredFormats.find((f) => f.id === activeFormatId) ||
      filteredFormats[0] ||
      null
    );
  }, [filteredFormats, activeFormatId]);

  const filteredSystems = useMemo(() => {
    const q = query.trim().toLowerCase();
    return GAMEPLAY_SYSTEMS.filter((s) => {
      const matchEvidence = evidenceFilter === 'ALL' || s.evidence === evidenceFilter;
      const matchQuery =
        !q ||
        s.title.toLowerCase().includes(q) ||
        s.ra2Behavior.toLowerCase().includes(q) ||
        s.godotApproach.toLowerCase().includes(q);
      return matchEvidence && matchQuery;
    });
  }, [evidenceFilter, query]);

  const handleDownloadReport = () => {
    const blob = new Blob([FULL_REPORT_MARKDOWN], { type: 'text/markdown;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'RED_ALERT_REBORN_RESEARCH_REPORT.md';
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  };

  const handleCopyCi = async () => {
    try {
      await navigator.clipboard.writeText(CI_WORKFLOW_SNIPPET);
      setCopiedCi(true);
      window.setTimeout(() => setCopiedCi(false), 1800);
    } catch {
      setCopiedCi(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#F7F5F0] text-[#1A1918]">
      {/* Reading progress hairline */}
      <div className="fixed top-0 left-0 right-0 h-[2px] z-50 bg-transparent pointer-events-none">
        <div
          className="h-full bg-[#1E3A8A] transition-[width] duration-100 ease-out"
          style={{ width: `${scrollProgress}%` }}
        />
      </div>

      {/* Top Bar Contract: exactly 3 zones separated by gap-8 */}
      <header className="sticky top-0 z-40 bg-[#F7F5F0]/95 backdrop-blur-sm border-b border-[#E4E0D8]">
        <div className="max-w-6xl mx-auto px-6 h-16 flex items-center justify-between gap-8">
          <a
            href="#top"
            className="font-serif text-lg font-semibold tracking-tight text-[#1A1918] whitespace-nowrap shrink-0"
          >
            Red Alert Reborn
          </a>

          <nav
            className="hidden md:flex items-center gap-6 text-sm font-medium text-[#57534E]"
            aria-label="Primary sections"
          >
            <a href="#audit" className="hover:text-[#1A1918] transition-colors whitespace-nowrap shrink-0">
              Audit
            </a>
            <a href="#formats" className="hover:text-[#1A1918] transition-colors whitespace-nowrap shrink-0">
              Formats
            </a>
            <a href="#systems" className="hover:text-[#1A1918] transition-colors whitespace-nowrap shrink-0">
              Systems
            </a>
            <a href="#architecture" className="hover:text-[#1A1918] transition-colors whitespace-nowrap shrink-0">
              Architecture
            </a>
            <a href="#roadmap" className="hover:text-[#1A1918] transition-colors whitespace-nowrap shrink-0">
              Roadmap
            </a>
          </nav>

          <button
            type="button"
            onClick={handleDownloadReport}
            className="inline-flex items-center gap-2 px-4 py-2 text-xs font-medium bg-[#1E3A8A] text-white hover:bg-[#172C6B] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            <Download className="w-3.5 h-3.5" aria-hidden="true" />
            Export Report
          </button>
        </div>
      </header>

      <main id="top" className="max-w-6xl mx-auto px-6 pb-24">
        {/* Monograph Cover Hero */}
        <section className="pt-14 pb-12 border-b border-[#E4E0D8]">
          <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
            Technical Dossier · Stage 1 Implemented · 29 December 2026
          </p>

          <h1
            className="font-serif text-[#1A1918] font-normal tracking-tight mt-4 max-w-4xl"
            style={{ fontSize: 'clamp(2.25rem, 4.2vw, 3.6rem)', lineHeight: 1.08, textWrap: 'balance' }}
          >
            Red Alert Reborn — Godot 4.8 Stage 1 &amp; Technical Research Monograph
          </h1>

          <p className="text-base sm:text-lg leading-relaxed text-[#44403C] max-w-2xl mt-6">
            Approved clean-room RTS architecture featuring <strong>Aegis Alliance</strong> vs <strong>Iron Pact</strong>. The playable Stage 1 Godot 4.8 prototype lives in <span className="font-mono text-sm text-[#1A1918]">RED_ALERT_REBORN/</span> (19 GDScript files, 5 JSON catalogs, Compatibility GLES3 renderer, automated tests, and Android ARM64 export config). Runtime verification and APK compilation remain <strong>blocked</strong> until executed in Godot 4.8 or GitHub Actions CI.
          </p>

          <div className="mt-10 pt-8 border-t border-[#E4E0D8] grid grid-cols-2 lg:grid-cols-4 gap-6">
            <div>
              <p className="text-xs uppercase tracking-wider text-[#57534E]">Engine Pin</p>
              <p className="text-sm font-semibold font-mono tabular-nums text-[#1A1918] mt-1">Godot 4.8 Stable</p>
              <p className="text-xs text-[#57534E] mt-0.5">Compatibility (GLES3)</p>
            </div>
            <div>
              <p className="text-xs uppercase tracking-wider text-[#57534E]">Android Target</p>
              <p className="text-sm font-semibold font-mono tabular-nums text-[#1A1918] mt-1">API 28+ · ARM64</p>
              <p className="text-xs text-[#57534E] mt-0.5">3 GB min / 4 GB pref</p>
            </div>
            <div>
              <p className="text-xs uppercase tracking-wider text-[#57534E]">Sim Benchmark</p>
              <p className="text-sm font-semibold font-mono tabular-nums text-[#1A1918] mt-1">20 / 30 / 60 Hz</p>
              <p className="text-xs text-[#57534E] mt-0.5">Runtime switchable</p>
            </div>
            <div>
              <p className="text-xs uppercase tracking-wider text-[#57534E]">Stage 1 Verification</p>
              <p className="text-sm font-semibold text-[#9A3412] mt-1">Blocked on CI</p>
              <p className="text-xs text-[#57534E] mt-0.5">No local Godot / APK</p>
            </div>
          </div>
        </section>

        {/* Epistemic Disclosure & Live Filter Bar */}
        <section className="py-6 border-b border-[#E4E0D8] flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
          <div className="flex flex-wrap items-center gap-1 bg-white p-1 border border-[#E4E0D8]" role="group" aria-label="Filter by evidence type">
            {(
              [
                ['ALL', 'All Findings'],
                ['VERIFIED_DOC', 'Verified Docs'],
                ['ENG_RECOMMENDATION', 'Engineering Recs'],
              ] as Array<[FilterOption, string]>
            ).map(([value, label]) => (
              <button
                key={value}
                type="button"
                onClick={() => setEvidenceFilter(value)}
                className={`px-3 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                  evidenceFilter === value
                    ? 'bg-[#1E3A8A] text-white'
                    : 'text-[#57534E] hover:text-[#1A1918]'
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          <label className="relative flex items-center w-full lg:w-72">
            <Search className="w-3.5 h-3.5 text-[#57534E] absolute left-3 pointer-events-none" aria-hidden="true" />
            <input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Filter formats and systems..."
              className="w-full bg-white border border-[#E4E0D8] pl-9 pr-3 py-2 text-xs text-[#1A1918] placeholder:text-[#78716C] focus:outline-none focus:border-[#1E3A8A]"
            />
          </label>
        </section>

        {/* Phase 0 Audit */}
        <section id="audit" className="pt-16 scroll-mt-20">
          <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
            01 · Phase 0 Capability Audit
          </p>
          <h2 className="font-serif text-3xl text-[#1A1918] mt-2">
            Direct Environment Inspection
          </h2>
          <p className="text-sm sm:text-base text-[#44403C] leading-relaxed max-w-2xl mt-3">
            All rows below reflect real command checks executed inside this workspace container on 29 December 2026. No Godot execution, automated GDScript test, or Android APK compilation was fabricated or run locally.
          </p>

          <div className="mt-8 bg-white border border-[#E4E0D8] overflow-x-auto">
            <table className="w-full text-left border-collapse min-w-[680px]">
              <thead>
                <tr className="border-b border-[#E4E0D8] bg-[#FAF9F6] text-xs uppercase tracking-wider text-[#57534E]">
                  <th className="py-3.5 px-5 font-medium">Capability</th>
                  <th className="py-3.5 px-5 font-medium">Measured State</th>
                  <th className="py-3.5 px-5 font-medium">Availability</th>
                  <th className="py-3.5 px-5 font-medium">Engineering Impact</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E4E0D8] text-sm">
                {PHASE_ZERO_AUDIT.map((row) => (
                  <tr key={row.capability} className="align-top">
                    <td className="py-4 px-5 font-medium text-[#1A1918] whitespace-nowrap">
                      {row.capability}
                    </td>
                    <td className="py-4 px-5 font-mono text-xs text-[#44403C] leading-relaxed">
                      {row.measuredState}
                    </td>
                    <td className="py-4 px-5 text-xs font-medium whitespace-nowrap">
                      <span className={row.ready ? 'text-[#14532D]' : 'text-[#9A3412]'}>
                        {row.ready ? 'Available' : 'Unavailable'}
                      </span>
                    </td>
                    <td className="py-4 px-5 text-xs text-[#57534E] leading-relaxed">
                      {row.impact}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        {/* Phase 1 File Format Inspector */}
        <section id="formats" className="pt-20 scroll-mt-20">
          <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
            02 · Phase 1 Reverse-Engineering Reference
          </p>
          <h2 className="font-serif text-3xl text-[#1A1918] mt-2">
            Original Red Alert 2 File Format Catalogue
          </h2>
          <p className="text-sm sm:text-base text-[#44403C] leading-relaxed max-w-2xl mt-3">
            Researched from public modding documentation (ModEnc, Shikadi ModdingWiki, PPM Forums, XCC Utilities). Select any format below to inspect its six required technical attributes and Godot 4 replacement strategy.
          </p>

          {filteredFormats.length === 0 ? (
            <div className="mt-8 bg-white border border-[#E4E0D8] p-8 text-sm text-[#57534E]">
              No file formats match the active filter. Switch back to &ldquo;All Findings&rdquo; or clear the search input.
            </div>
          ) : (
            <div className="mt-8 grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
              <div className="lg:col-span-4 bg-white border border-[#E4E0D8] divide-y divide-[#E4E0D8]">
                {filteredFormats.map((fmt) => {
                  const isActive = activeFormat?.id === fmt.id;
                  return (
                    <button
                      key={fmt.id}
                      type="button"
                      onClick={() => setActiveFormatId(fmt.id)}
                      className={`w-full text-left px-5 py-4 transition-colors cursor-pointer ${
                        isActive ? 'bg-[#1E3A8A] text-white' : 'hover:bg-[#FAF9F6] text-[#1A1918]'
                      }`}
                    >
                      <div className="flex items-baseline justify-between gap-2">
                        <span className="text-sm font-medium">{fmt.name}</span>
                        <span className={`font-mono text-xs whitespace-nowrap shrink-0 ${isActive ? 'text-white/80' : 'text-[#57534E]'}`}>
                          {fmt.extensions}
                        </span>
                      </div>
                      <p className={`text-xs mt-1 ${isActive ? 'text-white/75' : 'text-[#57534E]'}`}>
                        {fmt.group} · {EVIDENCE_LABELS[fmt.evidence]}
                      </p>
                    </button>
                  );
                })}
              </div>

              {activeFormat && (
                <article className="lg:col-span-8 bg-white border border-[#E4E0D8] p-6 sm:p-8">
                  <div className="pb-5 border-b border-[#E4E0D8]">
                    <p className="text-xs text-[#57534E]">
                      {activeFormat.group} · {EVIDENCE_LABELS[activeFormat.evidence]} · Source: {activeFormat.sourceNote}
                    </p>
                    <h3 className="font-serif text-2xl text-[#1A1918] mt-1.5">
                      {activeFormat.name}{' '}
                      <span className="font-mono text-base text-[#57534E]">
                        ({activeFormat.extensions})
                      </span>
                    </h3>
                  </div>

                  <dl className="divide-y divide-[#E4E0D8] text-sm">
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#57534E]">1. Purpose</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.purpose}</dd>
                    </div>
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#57534E]">2. Internal Structure</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.internalStructure}</dd>
                    </div>
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#57534E]">3. Technical Properties</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.technicalProperties}</dd>
                    </div>
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#57534E]">4. Relevant Tools</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.tools}</dd>
                    </div>
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#1E3A8A]">5. Godot 4 Mapping</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.godotRepresentation}</dd>
                    </div>
                    <div className="py-4 grid grid-cols-1 sm:grid-cols-4 gap-2">
                      <dt className="font-medium text-[#57534E]">6. IP / Replacement</dt>
                      <dd className="sm:col-span-3 leading-relaxed text-[#1A1918]">{activeFormat.ipStatus}</dd>
                    </div>
                  </dl>
                </article>
              )}
            </div>
          )}
        </section>

        {/* Phase 2 Gameplay Systems & Isometric Diagram */}
        <section id="systems" className="pt-20 scroll-mt-20 space-y-10">
          <div>
            <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
              03 · Phase 2 Gameplay Reconstruction
            </p>
            <h2 className="font-serif text-3xl text-[#1A1918] mt-2">
              Simulation Loop, Combat, Economy &amp; AI
            </h2>
          </div>

          <IsometricDiagram />

          {filteredSystems.length > 0 && (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              {filteredSystems.map((sys) => (
                <article key={sys.title} className="bg-white border border-[#E4E0D8] p-6">
                  <p className="text-xs text-[#57534E]">
                    {EVIDENCE_LABELS[sys.evidence]}
                  </p>
                  <h3 className="font-serif text-xl text-[#1A1918] mt-1">{sys.title}</h3>
                  <div className="mt-4 space-y-3 text-sm leading-relaxed">
                    <div>
                      <span className="font-medium text-[#57534E]">Original RA2 Mechanics: </span>
                      <span className="text-[#44403C]">{sys.ra2Behavior}</span>
                    </div>
                    <div className="pt-3 border-t border-[#E4E0D8]">
                      <span className="font-medium text-[#1E3A8A]">Godot 4 Design: </span>
                      <span className="text-[#1A1918]">{sys.godotApproach}</span>
                    </div>
                  </div>
                </article>
              ))}
            </div>
          )}

          {/* Phase 3 Open-Source Licensing */}
          <div className="pt-6">
            <h3 className="font-serif text-2xl text-[#1A1918]">
              Open-Source References &amp; License Boundaries
            </h3>
            <p className="text-sm text-[#57534E] mt-2 max-w-2xl leading-relaxed">
              EA released GPLv3 source code in early 2025 for Tiberian Dawn, Red Alert 1, Renegade, and Generals/Zero Hour—but Red Alert 2 and Tiberian Sun were omitted. OpenRA and Phobos serve strictly as clean-room architectural references.
            </p>
            <div className="mt-5 bg-white border border-[#E4E0D8] overflow-x-auto">
              <table className="w-full text-left border-collapse min-w-[640px]">
                <thead>
                  <tr className="border-b border-[#E4E0D8] bg-[#FAF9F6] text-xs uppercase tracking-wider text-[#57534E]">
                    <th className="py-3 px-5 font-medium">Project</th>
                    <th className="py-3 px-5 font-medium">License</th>
                    <th className="py-3 px-5 font-medium">Reference Scope</th>
                    <th className="py-3 px-5 font-medium">Legal Boundary</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E4E0D8] text-sm">
                  {OPEN_SOURCE_REFS.map((ref) => (
                    <tr key={ref.project} className="align-top">
                      <td className="py-3.5 px-5 font-medium text-[#1A1918] whitespace-nowrap">{ref.project}</td>
                      <td className="py-3.5 px-5 font-mono text-xs text-[#1E3A8A] whitespace-nowrap">{ref.license}</td>
                      <td className="py-3.5 px-5 text-xs text-[#44403C] leading-relaxed">{ref.scope}</td>
                      <td className="py-3.5 px-5 text-xs text-[#57534E] leading-relaxed">{ref.legalNote}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </section>

        {/* Phase 4–6 Architecture & Android */}
        <section id="architecture" className="pt-20 scroll-mt-20 space-y-10">
          <div>
            <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
              04 · Phases 4–6 &amp; 10 Proposal
            </p>
            <h2 className="font-serif text-3xl text-[#1A1918] mt-2">
              Godot 4 Architecture, Android UX &amp; CI Blueprint
            </h2>
            <p className="text-sm sm:text-base text-[#44403C] leading-relaxed max-w-2xl mt-3">
              Fourteen focused core managers replace deep per-unit scene trees. Simulation ticks run at a centralized 20 Hz with pooled projectiles, staggered target scans, and pre-baked directional atlases compressed with ASTC/ETC2.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-px bg-[#E4E0D8] border border-[#E4E0D8]">
            {CORE_MANAGERS.map((mgr) => (
              <div key={mgr.name} className="bg-white p-5">
                <p className="text-xs text-[#57534E]">{mgr.domain}</p>
                <h3 className="font-mono text-sm font-medium text-[#1A1918] mt-1">{mgr.name}</h3>
                <p className="text-xs text-[#44403C] leading-relaxed mt-2">{mgr.responsibility}</p>
              </div>
            ))}
          </div>

          {/* Android-First & Performance Target Columns */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <article className="bg-white border border-[#E4E0D8] p-6 sm:p-8">
              <h3 className="font-serif text-xl text-[#1A1918]">
                Android-First Touch &amp; Arabic RTL Controls
              </h3>
              <ul className="mt-4 space-y-2.5 text-sm text-[#44403C] leading-relaxed list-disc pl-5">
                <li>Single tap selects unit/building; tap ground moves; tap enemy attacks.</li>
                <li>Box marquee selection paired with an optional one-hand mode toggle (Select | Pan).</li>
                <li>Double tap selects visible units of matching class; two-finger drag pans; pinch zooms.</li>
                <li>Minimum 44×44 dp touch targets, safe-area inset handling, collapsible right construction drawer.</li>
                <li>Native Godot <span className="font-mono text-xs text-[#1A1918]">TranslationServer</span> + <span className="font-mono text-xs text-[#1A1918]">LAYOUT_DIRECTION_RTL</span> keeps Arabic UI clean while preserving LTR world space.</li>
              </ul>
            </article>

            <article className="bg-white border border-[#E4E0D8] p-6 sm:p-8">
              <h3 className="font-serif text-xl text-[#1A1918]">
                Mobile Performance Targets (Unverified)
              </h3>
              <dl className="mt-4 divide-y divide-[#E4E0D8] text-sm">
                <div className="py-2.5 flex justify-between gap-4">
                  <dt className="text-[#57534E]">Frame Rate Target</dt>
                  <dd className="font-mono text-xs text-[#1A1918] tabular-nums">60 FPS (30 FPS fallback)</dd>
                </div>
                <div className="py-2.5 flex justify-between gap-4">
                  <dt className="text-[#57534E]">Simultaneous Active Units</dt>
                  <dd className="font-mono text-xs text-[#1A1918] tabular-nums">120–200 units</dd>
                </div>
                <div className="py-2.5 flex justify-between gap-4">
                  <dt className="text-[#57534E]">Simulation Tick Budget</dt>
                  <dd className="font-mono text-xs text-[#1A1918] tabular-nums">&le; 4 ms @ 20 Hz</dd>
                </div>
                <div className="py-2.5 flex justify-between gap-4">
                  <dt className="text-[#57534E]">Draw Calls per Frame</dt>
                  <dd className="font-mono text-xs text-[#1A1918] tabular-nums">&le; 120 world + HUD</dd>
                </div>
                <div className="py-2.5 flex justify-between gap-4">
                  <dt className="text-[#57534E]">Runtime Network Calls</dt>
                  <dd className="font-mono text-xs text-[#1A1918] tabular-nums">0 (100% offline)</dd>
                </div>
              </dl>
              <p className="text-xs text-[#57534E] mt-4">
                These targets are engineering budgets only and will not be marked achieved until profiled on real Android smartphones.
              </p>
            </article>
          </div>

          {/* GitHub Actions Blueprint */}
          <div className="bg-white border border-[#E4E0D8] p-6 sm:p-8">
            <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 pb-4 border-b border-[#E4E0D8]">
              <div>
                <p className="text-xs text-[#57534E]">
                  .github/workflows/godot-android-ci.yml · Unexecuted Blueprint
                </p>
                <h3 className="font-serif text-xl text-[#1A1918] mt-1">
                  Automated Godot 4 Validation &amp; Debug APK Pipeline
                </h3>
              </div>
              <button
                type="button"
                onClick={handleCopyCi}
                className="inline-flex items-center gap-2 px-3.5 py-2 text-xs font-medium border border-[#E4E0D8] bg-[#FAF9F6] text-[#1A1918] hover:border-[#1E3A8A] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                {copiedCi ? <Check className="w-3.5 h-3.5 text-[#14532D]" aria-hidden="true" /> : <Copy className="w-3.5 h-3.5" aria-hidden="true" />}
                {copiedCi ? 'Copied' : 'Copy YAML'}
              </button>
            </div>
            <pre className="mt-4 bg-[#FAF9F6] border border-[#E4E0D8] p-4 font-mono text-xs leading-relaxed text-[#1A1918] overflow-x-auto">
              <code>{CI_WORKFLOW_SNIPPET}</code>
            </pre>
          </div>
        </section>

        {/* Roadmap & Approval Gate */}
        <section id="roadmap" className="pt-20 scroll-mt-20">
          <p className="text-xs font-medium tracking-widest uppercase text-[#57534E]">
            05 · Development Roadmap &amp; Governance
          </p>
          <h2 className="font-serif text-3xl text-[#1A1918] mt-2">
            Stage Status &amp; Approval Gate
          </h2>
          <p className="text-sm sm:text-base text-[#44403C] leading-relaxed max-w-2xl mt-3">
            The Stage 1 Godot 4.8 prototype is implemented under <span className="font-mono text-xs text-[#1A1918]">RED_ALERT_REBORN/</span> and documented in <span className="font-mono text-xs text-[#1A1918]">/docs/</span>. Stage 2 will not begin until all Stage 1 acceptance tests pass in Godot 4.8 Stable and on Android ARM64 CI.
          </p>

          <div className="mt-8 bg-white border border-[#E4E0D8] overflow-x-auto">
            <table className="w-full text-left border-collapse min-w-[640px]">
              <thead>
                <tr className="border-b border-[#E4E0D8] bg-[#FAF9F6] text-xs uppercase tracking-wider text-[#57534E]">
                  <th className="py-3.5 px-5 font-medium">Phase</th>
                  <th className="py-3.5 px-5 font-medium">Deliverable</th>
                  <th className="py-3.5 px-5 font-medium">Status</th>
                  <th className="py-3.5 px-5 font-medium">Gate Note</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E4E0D8] text-sm">
                {ROADMAP_ROWS.map((row) => (
                  <tr key={row.phase}>
                    <td className="py-3.5 px-5 font-mono text-xs text-[#57534E] whitespace-nowrap">{row.phase}</td>
                    <td className="py-3.5 px-5 font-medium text-[#1A1918]">{row.deliverable}</td>
                    <td className="py-3.5 px-5 font-mono text-xs whitespace-nowrap">
                      <span
                        className={
                          row.status === 'VERIFIED'
                            ? 'text-[#14532D]'
                            : row.status === 'IMPLEMENTED'
                              ? 'text-[#1E3A8A]'
                              : row.status === 'BLOCKED'
                                ? 'text-[#9A3412]'
                                : 'text-[#57534E]'
                        }
                      >
                        {row.status}
                      </span>
                    </td>
                    <td className="py-3.5 px-5 text-xs text-[#57534E]">{row.gateNote}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </main>

      <footer className="border-t border-[#E4E0D8] bg-white">
        <div className="max-w-6xl mx-auto px-6 py-8 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 text-xs text-[#57534E]">
          <p>
            Red Alert Reborn Research Dossier · Original clean-room specification inspired by classic isometric RTS design.
          </p>
          <button
            type="button"
            onClick={handleDownloadReport}
            className="text-[#1E3A8A] font-medium hover:underline whitespace-nowrap shrink-0 cursor-pointer text-left"
          >
            Download Markdown Report
          </button>
        </div>
      </footer>
    </div>
  );
}
