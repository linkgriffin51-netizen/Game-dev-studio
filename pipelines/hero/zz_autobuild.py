# Builds the character described by the loaded .mhm, pushes selected muscle sliders past their
# normal limit, exports FBX and quits. Driven by environment variables so it does nothing in normal use.
import os, sys, importlib
import log
from core import G

EXTRA = {
    # modifier name fragment -> (slider value, raw target weight override or None)
    'torso/torso-muscle-pectoral': (1.0, 2.2),
    'torso/torso-muscle-dorsi': (1.0, 1.5),
    'torso/torso-vshape': (1.0, 1.3),
    'torso/torso-scale-horiz': (0.35, None),
    'torso/torso-scale-depth': (0.35, None),
    'armslegs/l-upperarm-shoulder-muscle': (1.0, 1.6),
    'armslegs/r-upperarm-shoulder-muscle': (1.0, 1.6),
    'armslegs/l-upperarm-muscle': (1.0, 1.6),
    'armslegs/r-upperarm-muscle': (1.0, 1.6),
    'armslegs/l-lowerarm-muscle': (1.0, 1.3),
    'armslegs/r-lowerarm-muscle': (1.0, 1.3),
    'armslegs/l-upperleg-muscle': (1.0, 1.3),
    'armslegs/r-upperleg-muscle': (1.0, 1.3),
    'armslegs/l-lowerleg-muscle': (1.0, 1.2),
    'armslegs/r-lowerleg-muscle': (1.0, 1.2),
    'neck/neck-scale-horiz': (0.6, None),
    'neck/neck-scale-depth': (0.4, None),
    'stomach/stomach-tone': (1.0, None),
    'hip/hip-waist': (-0.3, None),
    'chin/chin-width': (0.4, None),
    'chin/chin-bones': (0.5, None),
}

def build():
    out = os.environ['MH_AUTOBUILD_OUT']
    try:
        human = G.app.selectedHuman
        for name in human.getModifierNames() if hasattr(human, 'getModifierNames') else [m.fullName for m in human.modifiers]:
            for key, (value, raw) in EXTRA.items():
                if name.startswith(key + '-') or name == key:
                    mod = human.getModifier(name)
                    mod.setValue(value)
                    log.message('AUTOBUILD set %s = %s', name, value)
                    if raw is not None:
                        for tpath, _ in mod.targets:
                            if human.getDetail(tpath) > 0.0:
                                human.setDetail(tpath, raw)
                                log.message('AUTOBUILD boost %s -> %s', tpath, raw)
        human.applyAllTargets()
        mod = importlib.import_module('9_export_fbx')
        mh2fbx = importlib.import_module('9_export_fbx.mh2fbx')
        cfg = mod.FbxConfig()
        cfg.feetOnGround = True
        cfg.scale = 1.0
        cfg.unit = 'decimeter'
        cfg.binary = True
        cfg.hiddenGeom = False
        cfg.setHuman(human)
        mh2fbx.exportFbx(os.path.join(out, 'hero.fbx'), cfg)
        log.message('AUTOBUILD export done')
        try:
            G.app.modelCamera.setRotation([0, 0, 0]) if hasattr(G.app, 'modelCamera') else None
            G.app.redraw()
            import mh
            mh.grabScreen(0, 0, G.windowWidth, G.windowHeight, os.path.join(out, 'screen.png'))
        except Exception as e:
            log.message('AUTOBUILD screenshot failed %s', e)
    except Exception:
        import traceback
        log.message('AUTOBUILD FAILED\n%s', traceback.format_exc())
    finally:
        os._exit(0)

def load(app):
    if 'MH_AUTOBUILD_OUT' in os.environ:
        from PyQt5 import QtCore
        QtCore.QTimer.singleShot(int(os.environ.get('MH_AUTOBUILD_DELAY', '25000')), build)

def unload(app):
    pass
