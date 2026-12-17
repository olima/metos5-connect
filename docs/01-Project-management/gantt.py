import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt, matplotlib.dates as mdates
from matplotlib.patches import FancyBboxPatch
from datetime import date, timedelta as td
plt.rcParams["font.family"]="DejaVu Sans"
G="#0A876A"; INK="#333333"; MUTED="#777777"; BAND="#F4F8F6"
rows=[ # (label, start, end, hours)
 ("Phase 1 – Conception",None,None,None),
 ("WP0  Conception & documentation",date(2026,11,16),date(2026,12,11),24),
 ("Phase 2 – Development / reflection",None,None,None),
 ("WP1  Project setup, CI, build flavors",date(2026,12,16),date(2026,12,22),8),
 ("WP2  BLE protocol codec",date(2027,1,4),date(2027,1,15),20),
 ("WP3  BLE connection manager",date(2027,1,11),date(2027,1,22),20),
 ("WP4  Simulated station & demo data",date(2026,12,21),date(2027,1,8),14),
 ("WP5  Scan & connect UI, scan filter",date(2027,1,18),date(2027,1,27),10),
 ("WP6  System info & sensor dashboard",date(2027,1,25),date(2027,2,3),12),
 ("WP7  Configuration (write-then-verify)",date(2027,2,1),date(2027,2,12),16),
 ("WP8  Logs & diagnostics",date(2027,2,8),date(2027,2,19),16),
 ("WP9  Signal analyzer",date(2027,1,25),date(2027,2,5),12),
 ("WP13 Tests (unit, widget, integration)",date(2026,12,21),date(2027,3,19),20),
 ("WP14 Phase 2 documentation",date(2027,2,15),date(2027,2,22),12),
 ("Phase 3 – Finalization",None,None,None),
 ("WP10 Guided commissioning wizard",date(2027,3,1),date(2027,3,5),8),
 ("WP11 Store-and-forward sync",date(2027,3,1),date(2027,3,12),18),
 ("WP12 Localization EN/DE",date(2027,3,15),date(2027,3,17),4),
 ("WP15 Field test, .apk, guide, abstract, zip",date(2027,3,15),date(2027,3,29),20),
]
ms=[("Phase 1 feedback",date(2026,12,15)),("Phase 2 submission",date(2027,2,22)),("Final submission",date(2027,3,31))]
fig,ax=plt.subplots(figsize=(11,6.6),dpi=200)
n=len(rows); y=n-1; ylab=[]
for lab,s,e,h in rows:
    if s is None:
        ax.axhspan(y-0.5,y+0.5,color=BAND,zorder=0)
        ylab.append((y,lab,True))
    else:
        x0=mdates.date2num(s); w=mdates.date2num(e+td(days=1))-x0
        ax.add_patch(FancyBboxPatch((x0,y-0.28),w,0.56,boxstyle="round,pad=0,rounding_size=1.2",
                     linewidth=0,facecolor=G,zorder=2,mutation_aspect=0.12))
        ax.text(x0+w+1,y,f"{h} h",va="center",fontsize=8,color=MUTED,zorder=4,bbox=dict(facecolor="white",edgecolor="none",pad=0.6))
        ylab.append((y,lab,False))
    y-=1
for lab,d in ms:
    x=mdates.date2num(d)
    ax.axvline(x,color=INK,lw=1,ls=(0,(3,3)),zorder=1)
    ax.plot([x],[n-0.35],marker="D",ms=7,color=INK,zorder=3,clip_on=False)
    ax.text(x,n+0.05,lab+"\n"+d.strftime("%d %b %Y"),ha="center",va="bottom",fontsize=8,color=INK)
ax.axvspan(mdates.date2num(date(2026,12,24)),mdates.date2num(date(2027,1,2)),color="#EEEEEE",zorder=0)
ax.text(mdates.date2num(date(2026,12,28)),-0.9,"holidays",ha="center",fontsize=7.5,color=MUTED)
ax.set_xlim(mdates.date2num(date(2026,11,9)),mdates.date2num(date(2027,4,8)))
ax.set_ylim(-1.2,n+0.2)
ax.xaxis.set_major_locator(mdates.MonthLocator()); ax.xaxis.set_major_formatter(mdates.DateFormatter("%b %Y"))
ax.xaxis.set_minor_locator(mdates.WeekdayLocator(byweekday=0))
ax.grid(axis="x",which="minor",color="#EEEEEE",lw=0.6,zorder=0)
ax.grid(axis="x",which="major",color="#DDDDDD",lw=0.8,zorder=0)
ax.set_yticks([p[0] for p in ylab]); ax.set_yticklabels([p[1] for p in ylab],fontsize=9,color=INK)
for t,p in zip(ax.get_yticklabels(),ylab):
    if p[2]: t.set_fontweight("bold"); t.set_fontsize(9.5)
ax.tick_params(axis="y",length=0,pad=8)
for sp in ["top","right","left"]: ax.spines[sp].set_visible(False)
ax.spines["bottom"].set_color("#BBBBBB"); ax.tick_params(axis="x",colors=INK,labelsize=9)
# push bars right of label area
ax.set_xlim(mdates.date2num(date(2026,11,9)),mdates.date2num(date(2027,4,12)))
for t in ax.texts:
    pass
plt.tight_layout(); plt.savefig("gantt.png",dpi=200,facecolor="white")
