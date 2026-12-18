"""Create a Finder drag-install image. Build-time libraries only."""
import os
import plistlib
import subprocess
import sys
import tempfile
from pathlib import Path

from ds_store import DSStore
from mac_alias import Alias


def run(*args):
    subprocess.run(args, check=True)


def layout(volume, pair):
    width=752 if pair else 640
    arrow_target=608 if pair else 484
    alias=Alias.for_file(str(volume/'.background.tiff'))
    window={
        'WindowBounds': '{{170, 150}, {%d, 460}}' % width,
        'ShowToolbar':False, 'ShowStatusBar':False, 'ShowTabView':False,
        'ShowSidebar':False,'ContainerShowSidebar':False,'SidebarWidth':0,
        'ShowPathbar':False,'PreviewPaneVisibility':False,
    }
    view={
        'viewOptionsVersion':1, 'backgroundColorBlue':1.0,'backgroundColorGreen':1.0,'backgroundColorRed':1.0,
        'backgroundType':2, 'backgroundImageAlias':alias.to_bytes(),
        'gridOffsetX':0.0,'gridOffsetY':0.0,'gridSpacing':90.0,'arrangeBy':'none',
        'showIconPreview':False, 'showItemInfo':False,'labelOnBottom':True,
        'textSize':13.0,'iconSize':104.0, 'scrollPositionX':0.0,'scrollPositionY':0.0,
    }
    apps=sorted(volume.glob('*.app'))
    if len(apps)!=(2 if pair else 1):
        raise RuntimeError('Unexpected application count')
    with DSStore.open(str(volume/'.DS_Store'),'w+') as store:
        root=store['.']
        root['vSrn']=('long',1)
        root['bwsp']=window
        root['icvp']=view
        root['icvl']=('type',b'icnv')
        for app,x in zip(apps, [102,278] if pair else [156]):
            store[app.name]['Iloc']=(x,163)
        store['Applications']['Iloc']=(arrow_target,163)


def build(product, apps, background, output):
    pair=product=='Pair'
    title='LightGauge' if pair else 'LightGauge '+product
    selected={'Desk':['轻览仪表'],'Flow':['轻览网速'],'Pair':['轻览仪表','轻览网速']}[product]
    if output.exists():
        raise FileExistsError(output)
    output.parent.mkdir(exist_ok=True,parents=True)
    for name in selected:
        src=apps/(name+'.app')
        run('codesign','--verify','--strict',src)
        info=plistlib.loads((src/'Contents/Info.plist').read_bytes())
        exe=src/'Contents/MacOS'/info['CFBundleExecutable']
        if subprocess.check_output(['lipo','-archs',exe]).strip()!=b'arm64':
            raise RuntimeError('Expected arm64 executable')
        if not (src/'Contents/Resources/LICENSE.txt').is_file():
            raise RuntimeError('Missing license')
    with tempfile.TemporaryDirectory() as folder:
        image=Path(folder)/'stage.dmg'
        run('hdiutil','create','-quiet','-fs','HFS+','-size','18m','-volname',title,image)
        result=plistlib.loads(subprocess.check_output(['hdiutil','attach','-nobrowse','-noautoopen','-readwrite','-plist',image]))
        devices=result['system-entities']
        try:
            volume=Path(next(d['mount-point'] for d in devices if 'mount-point' in d))
            if volume.parent!=Path('/Volumes') or volume.name!=title:
                raise RuntimeError(f'Eject the existing {title} volume and try again.')
            for name in selected:
                src=apps/(name+'.app')
                run('ditto','--norsrc','--noextattr','--noacl',src,volume/src.name)
            os.symlink('/Applications',volume/'Applications')
            run('cp','-X',background,volume/'.background.tiff')
            layout(volume,pair)
        finally:
            run('hdiutil','detach','-quiet',devices[0]['dev-entry'])
        run('hdiutil','convert','-quiet',image,'-format','UDZO','-imagekey','zlib-level=9','-o',output)
        run('hdiutil','verify','-quiet',output)
        print(output)


if __name__=='__main__':
    if len(sys.argv)!=5 or sys.argv[1] not in ('Desk','Flow','Pair'):
        raise SystemExit('Usage: DiskImage.py Desk|Flow|Pair APP_DIRECTORY BACKGROUND_TIFF OUTPUT_DMG')
    build(sys.argv[1], *(Path(p).resolve() for p in sys.argv[2:]))
