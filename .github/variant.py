import glob, sys
v = sys.argv[1]
if v == 'colour':
    # The theme names a colour for the bar, so Android need not take it from the window.
    for p in glob.glob('android/app/src/main/res/values*/styles.xml'):
        s = open(p).read()
        s = s.replace('</style>', '    <item name="android:navigationBarColor">@android:color/transparent</item>\n    </style>')
        open(p, 'w').write(s)
elif v == 'darkwindow':
    for p in glob.glob('android/app/src/main/res/values*/styles.xml'):
        s = open(p).read()
        i = s.index('NormalTheme')
        s = s[:i] + s[i:].replace('@color/launch', '@android:color/black')
        open(p, 'w').write(s)
elif v == 'background':
    p = 'android/app/src/main/kotlin/edu/gulmohar/campus/MainActivity.kt'
    s = open(p).read()
    s = s.replace('    // A foldable phone is a tablet once it is opened.', """    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        window.setBackgroundDrawable(null)
    }

    // A foldable phone is a tablet once it is opened.""")
    open(p, 'w').write(s)
