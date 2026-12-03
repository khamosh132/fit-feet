# Generates the Fit Feet app icon as an SVG preview and Android vector drawables.
def circ(cx,cy,r): return f"M{cx-r},{cy} a{r},{r} 0 1,0 {2*r},0 a{r},{r} 0 1,0 {-2*r},0 Z"
SOLE="M47,50 C46.5,44 52,40.5 58.5,41.5 C65.5,42.5 68.5,49 66.5,57 C64.6,64.5 62.4,68.5 63.2,75 C64,82.5 59.2,87.2 53,86.5 C46.2,85.7 43.8,79.5 44.8,72.5 C45.8,65.5 47.4,58 47,50 Z"
TOES=[circ(60.2,35.6,5.6),circ(51.8,34.2,4.3),circ(45.2,37.2,3.6),circ(40.6,42.4,3.0)]
FOOT=SOLE+" "+" ".join(TOES)
LINES=[(26,52,40),(20,61,37),(25,70,38)]
def line(x1,y,x2,w=5.0): k=2.2; return f"M{x1+k},{y-w/2} H{x2+k} L{x2-k},{y+w/2} H{x1-k} Z"
SPEED=" ".join(line(a,y,b) for a,y,b in LINES)
LIME="#C6FF00"; ORANGE="#FF4D1A"; BG="#0B0B0F"
ROT=16; PIV=(54,60)
SLASH="M70,0 H108 V108 H30 Z"  # diagonal energy band in the background
svg=f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="432" height="432">
<defs><clipPath id="c"><circle cx="54" cy="54" r="54"/></clipPath></defs>
<g clip-path="url(#c)"><rect width="108" height="108" fill="{BG}"/><path d="{SLASH}" fill="#16161C"/>
<g transform="translate(4,2)"><path d="{SPEED}" fill="{ORANGE}"/>
<g transform="rotate({ROT} {PIV[0]} {PIV[1]})"><path d="{FOOT}" fill="{LIME}"/></g></g></g></svg>'''
open('/home/claude/fit-feet/design/app_icon.svg','w').write(svg)
fg=f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Fit Feet app icon: lime footprint with orange speed lines. Source: design/app_icon.svg -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="4" android:translateY="2">
        <path android:fillColor="{ORANGE}" android:pathData="{SPEED}"/>
        <group android:rotation="{ROT}" android:pivotX="{PIV[0]}" android:pivotY="{PIV[1]}">
            <path android:fillColor="{LIME}" android:pathData="{FOOT}"/>
        </group>
    </group>
</vector>
'''
bg=f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="{BG}" android:pathData="M0,0 H108 V108 H0 Z"/>
    <path android:fillColor="#16161C" android:pathData="{SLASH}"/>
</vector>
'''
mono=f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="4" android:translateY="2">
        <path android:fillColor="#FFFFFFFF" android:pathData="{SPEED}"/>
        <group android:rotation="{ROT}" android:pivotX="{PIV[0]}" android:pivotY="{PIV[1]}">
            <path android:fillColor="#FFFFFFFF" android:pathData="{FOOT}"/>
        </group>
    </group>
</vector>
'''
# Small white status-bar icon (24dp): just the footprint.
stat=f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="-4" android:translateY="-4" android:scaleX="1.25" android:scaleY="1.25" android:pivotX="54" android:pivotY="58">
        <group android:rotation="{ROT}" android:pivotX="{PIV[0]}" android:pivotY="{PIV[1]}">
            <path android:fillColor="#FFFFFFFF" android:pathData="{FOOT}"/>
        </group>
    </group>
</vector>
'''
R='/home/claude/fit-feet/android/app/src/main/res/'
open(R+'drawable/ic_launcher_foreground.xml','w').write(fg)
open(R+'drawable/ic_launcher_background.xml','w').write(bg)
open(R+'drawable/ic_launcher_monochrome.xml','w').write(mono)
open(R+'drawable/ic_stat_fitfeet.xml','w').write(stat)
open(R+'mipmap-anydpi-v26/ic_launcher.xml','w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''')
