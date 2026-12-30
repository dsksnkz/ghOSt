import importlib.util
import base64
import json
import io
import os
from pathlib import Path
import tempfile
import unittest
import wave
from unittest.mock import patch

root=Path(__file__).parents[1]/'config/quickshell/ghost-bar'
def module(name):
    spec=importlib.util.spec_from_file_location(name,root/(name+'.py'))
    value=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(value)
    return value
backend=module('settings_backend')
workspace=module('workspace_scroll')
capture=module('capture')

class Settings(unittest.TestCase):
    def setUp(self):
        self.directory=tempfile.TemporaryDirectory()
        self.env=patch.dict(os.environ,{'XDG_CONFIG_HOME':self.directory.name+'/config','XDG_STATE_HOME':self.directory.name+'/state'})
        self.env.start()
    def tearDown(self):
        self.env.stop()
        self.directory.cleanup()
    def test_tracking_off_by_default(self):
        self.assertFalse(backend.preferences()['usageTracking'])
        self.assertEqual(backend.usage()['seconds'],0)
        self.assertFalse(backend.paths()[1].exists())
    def test_auto_hide_bar_is_off_by_default_and_persists(self):
        self.assertFalse(backend.preferences()['autoHideBar'])
        backend.setting('autoHideBar', 'true')
        self.assertTrue(backend.preferences()['autoHideBar'])
        with self.assertRaises(ValueError):
            backend.setting('autoHideBar', 'maybe')
        backend.setting('autoHideBar', 'false')
        self.assertFalse(backend.preferences()['autoHideBar'])
    def test_workspace_style_defaults_to_numbers_and_persists(self):
        self.assertEqual(backend.preferences()['workspaceStyle'],'numbers')
        backend.setting('workspaceStyle','pills')
        self.assertEqual(backend.preferences()['workspaceStyle'],'pills')
        for value in ('dots','Pills','','1'):
            with self.assertRaises(ValueError):backend.setting('workspaceStyle',value)
        self.assertEqual(backend.preferences()['workspaceStyle'],'pills')
        backend.setting('workspaceStyle','numbers')
        self.assertEqual(backend.preferences()['workspaceStyle'],'numbers')
    def test_unknown_saved_workspace_style_falls_back(self):
        for value in ('dots',3,None,['pills']):
            backend.save(backend.paths()[0],{'workspaceStyle':value})
            self.assertEqual(backend.preferences()['workspaceStyle'],'numbers')
    def test_multi_output_defaults_and_saved_value_is_sanitized(self):
        self.assertEqual(backend.preferences()['multiOutput'],{'mode':'off','devices':[]})
        backend.save(backend.paths()[0],{'multiOutput':{'mode':'combined','devices':[
            'speakers','speakers','bad name','ghost_multi_output',3,'headphones']}})
        self.assertEqual(backend.preferences()['multiOutput'],
            {'mode':'combined','devices':['speakers','headphones']})
        for value in ('loud', 3, None, {'mode':'combined','devices':'speakers'}):
            backend.save(backend.paths()[0],{'multiOutput':value})
            self.assertEqual(backend.preferences()['multiOutput'],{'mode':'off','devices':[]})
    def test_old_sounds_key_is_dropped(self):
        backend.save(backend.paths()[0], {'sounds': {'volume': 37}})
        self.assertNotIn('sounds', backend.preferences())
    def test_preferences_are_independent_and_persistent(self):
        backend.setting('widgets.network','false')
        backend.setting('reducedMotion','true')
        self.assertFalse(backend.preferences()['widgets']['network'])
        self.assertTrue(backend.preferences()['reducedMotion'])
        self.assertEqual(backend.paths()[0].stat().st_mode&0o777,0o600)
    def test_scales_default_to_one_and_persist_within_range(self):
        self.assertEqual(backend.preferences()['shellScale'],1.0)
        self.assertEqual(backend.preferences()['settingsZoom'],1.0)
        backend.setting('shellScale','1.25')
        backend.setting('settingsZoom','0.80')
        self.assertEqual(backend.preferences()['shellScale'],1.25)
        self.assertEqual(backend.preferences()['settingsZoom'],0.8)
        for value in ('0.5','2','big','nan'):
            with self.assertRaises(ValueError):backend.setting('shellScale',value)
        self.assertEqual(backend.preferences()['shellScale'],1.25)
    def test_out_of_range_saved_scale_falls_back(self):
        for value in (3,'1.2',True,None):
            backend.save(backend.paths()[0],{'shellScale':value})
            self.assertEqual(backend.preferences()['shellScale'],1.0)
    def test_unknown_or_wrong_typed_setting_rejected(self):
        for key,value in [('widgets.missing','true'),('wallpaper','true'),('usageTracking','yes')]:
            with self.assertRaises(ValueError):backend.setting(key,value)
        self.assertFalse(backend.paths()[0].exists())
    def test_corrupt_preferences_fall_back(self):
        for value in ([],{'widgets':3},{'usageTracking':'true'}):
            backend.save(backend.paths()[0],value)
            self.assertFalse(backend.preferences()['usageTracking'])
            self.assertTrue(backend.preferences()['widgets']['network'])
    def test_read_only_status_never_calls_setter(self):
        with patch.object(backend,'run',side_effect=OSError('unavailable')) as run:
            state=backend.status()
            self.assertIsNone(state['notifications'])
            self.assertIsNone(state['brightness'])
            self.assertIn('storage',state)
            for call in run.call_args_list:
                self.assertNotIn('set',call.args[0])
    def test_brightness_rejects_invalid_without_action(self):
        for value in ('-1','0','101','nan','inf','not a number'):
            with patch.object(backend,'run') as run:
                with self.assertRaises(ValueError):backend.action('brightness',value)
                run.assert_not_called()
    def test_brightness_is_bounded_argument_vector(self):
        with patch.object(backend,'run') as run:
            backend.action('brightness','69')
            run.assert_called_once_with(['brightnessctl','set','69%'])
    def test_local_image_validation_and_url_spaces(self):
        image=Path(self.directory.name)/'sample image.png'
        image.write_bytes(b'fixture')
        self.assertEqual(backend.wallpaper_path(image.as_uri()),image)
        for value in ('https://example.com/picture.png','file://remote/picture.png',str(image.with_suffix('.sh'))):
            with self.assertRaises(ValueError):backend.wallpaper_path(value)
    def test_wallpaper_saved_only_after_success(self):
        image=Path(self.directory.name)/'image.png';image.write_bytes(b'fixture')
        with patch.object(backend,'run',side_effect=ValueError('awww unavailable')):
            with self.assertRaises(ValueError):backend.action('wallpaper',str(image))
        self.assertNotIn('wallpaper',backend.preferences())
    def test_no_notification_owner_no_action(self):
        with patch.object(backend,'status',return_value={'notifications':None}),patch.object(backend,'run') as run:
            with self.assertRaises(ValueError):backend.action('dnd','true')
            run.assert_not_called()
    def test_notifications_use_the_owned_bridge_not_swaync(self):
        with patch.object(backend,'status',return_value={'notifications':{}}),patch.object(backend,'run') as run:
            for name,value in (('dnd','true'),('dnd','false'),('notifications','')):
                with self.assertRaises(ValueError):backend.action(name,value)
            run.assert_not_called()
    def test_unknown_action_is_rejected(self):
        with patch.object(backend,'run') as run:
            with self.assertRaises(ValueError):backend.action('reboot','')
            run.assert_not_called()
    def test_hostname_invalid_input_never_dispatches(self):
        for value in ('', '--reboot', 'name with spaces', 'UPPERCASE', '-edge', 'edge-', 'x'*64, 'host\n'):
            with self.subTest(value=value), patch.object(backend, 'run') as run:
                with self.assertRaises(ValueError):backend.action('hostname', value)
                run.assert_not_called()
    def test_hostname_is_explicit_bounded_argument_vector(self):
        with patch.object(backend, 'run') as run:
            backend.action('hostname', 'unit-001')
            run.assert_called_once_with(['hostnamectl','--no-ask-password','--static','hostname','unit-001'])
        self.assertFalse(backend.paths()[0].exists())
    def test_login_picture_uses_account_service_and_shrinks_large_files(self):
        small=Path(self.directory.name)/'small.png'
        small.write_bytes(b'x')
        with patch.object(backend,'run',side_effect=['o "/org/freedesktop/Accounts/User1"','']) as run:
            backend.login_picture(small)
        self.assertEqual(run.call_args_list[1].args[0][-5:],['/org/freedesktop/Accounts/User1','org.freedesktop.Accounts.User','SetIconFile','s',str(small)])
        large=Path(self.directory.name)/'large.png'
        large.write_bytes(b'x'*(1024*1024+1))
        with patch.object(backend,'run',side_effect=['','o "/org/freedesktop/Accounts/User1"','']) as run:
            backend.login_picture(large)
        self.assertEqual(run.call_args_list[0].args[0][0],'magick')
        self.assertEqual(run.call_args_list[2].args[0][-1],str(large.with_name('large-login.jpg')))
        with patch.object(backend,'run',side_effect=ValueError('denied')):
            with self.assertRaisesRegex(ValueError,'login screen picture not updated'):backend.login_picture(small)
    def test_profile_copy_preserves_original_and_preferences(self):
        image=Path(self.directory.name)/'my picture.png'
        data=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aFfsAAAAASUVORK5CYII=')
        image.write_bytes(data)
        backend.setting('widgets.network','false')
        with patch.object(backend,'login_picture') as login,patch.object(backend,'run') as run:
            backend.action('profile-picture',image.as_uri())
            run.assert_not_called()
            login.assert_called_once()
        selected=Path(backend.unquote(backend.urlparse(backend.preferences()['profilePicture']).path))
        self.assertNotEqual(selected,image)
        self.assertEqual(selected.read_bytes(),data)
        self.assertEqual(image.read_bytes(),data)
        self.assertEqual(selected.stat().st_mode&0o777,0o600)
        self.assertFalse(backend.preferences()['widgets']['network'])
        with patch.object(backend,'login_picture'):
            backend.action('profile-picture',image.as_uri())
        self.assertEqual(len(list(selected.parent.glob('*.png'))),1)
    def test_profile_rejects_nonimage_and_remote_without_preference_change(self):
        image=Path(self.directory.name)/'not-image.png';image.write_bytes(b'not an image')
        for value in (str(image),'https://example.com/picture.png','file://remote/image.png'):
            with self.subTest(value=value), patch.object(backend,'run') as run:
                with self.assertRaises(ValueError):backend.action('profile-picture',value)
                run.assert_not_called()
        self.assertNotIn('profilePicture',backend.preferences())
    def test_failed_hostname_does_not_fake_new_name(self):
        with patch.object(backend,'run',side_effect=ValueError('Permission denied')):
            with self.assertRaises(ValueError):backend.action('hostname','unit-002')
        self.assertFalse(backend.paths()[0].exists())
    def test_history_counts_only_observed_display_on_intervals(self):
        backend.setting('usageTracking','true')
        with patch.object(backend.time,'time',side_effect=[100,160,220]),patch.object(backend,'battery',return_value=None),patch.object(backend,'run',side_effect=[json.dumps([{'dpmsStatus':True}]),json.dumps([{'dpmsStatus':False}])]):
            backend.usage(True);backend.usage(True);backend.usage(True)
        self.assertEqual(backend.usage()['seconds'],60)
    def test_history_never_backfills_suspension(self):
        backend.setting('usageTracking','true')
        with patch.object(backend.time,'time',side_effect=[100,1000]),patch.object(backend,'battery',return_value=None),patch.object(backend,'run') as run:
            backend.usage(True);backend.usage(True)
            run.assert_not_called()
        self.assertEqual(backend.usage()['seconds'],0)

class FakePulse:
    def __init__(self):
        self.sinks = {'speakers','headphones','hdmi'}
        self.modules = {}
        self.default = 'headphones'
        self.next_id = 700
        self.fail_on = None
        self.loads = 0
        self.calls = []
    def __call__(self, argv):
        self.calls.append(argv)
        if argv[0] != 'pactl':
            raise OSError('unavailable')
        if argv[1:3] == ['list','short']:
            if argv[3] == 'sinks':
                names = sorted(self.sinks)
                if any(name == 'module-combine-sink' for name,_ in self.modules.values()):
                    names.append(backend.MULTI_SINK)
                return '\n'.join(f'{i}\t{name}\tPipeWire\tfloat32le 2ch' for i,name in enumerate(names))
            if argv[3] == 'modules':
                return '\n'.join(f'{ident}\t{name}\t{args}' for ident,(name,args) in self.modules.items())
        if argv[1:] == ['get-default-sink']:
            return self.default
        if argv[1] == 'set-default-sink':
            if argv[2] not in self.sinks and argv[2] != backend.MULTI_SINK:
                raise ValueError('No such sink')
            if argv[2] == backend.MULTI_SINK and not any(name == 'module-combine-sink' for name,_ in self.modules.values()):
                raise ValueError('No such sink')
            self.default = argv[2]
            return ''
        if argv[1] == 'load-module':
            self.loads += 1
            if self.fail_on == self.loads:
                raise ValueError('load failed')
            ident = str(self.next_id); self.next_id += 1
            self.modules[ident] = (argv[2], argv[3] if len(argv) > 3 else '')
            return ident
        if argv[1] == 'unload-module':
            self.modules.pop(argv[2], None)
            if not any(name == 'module-combine-sink' for name,_ in self.modules.values()):
                pass
            if self.default == backend.MULTI_SINK and not any(name == 'module-combine-sink' for name,_ in self.modules.values()):
                self.default = 'headphones'
            return ''
        raise AssertionError(argv)

class MultiOutput(unittest.TestCase):
    def setUp(self):
        self.directory=tempfile.TemporaryDirectory()
        self.env=patch.dict(os.environ,{'XDG_CONFIG_HOME':self.directory.name+'/config',
                                        'XDG_STATE_HOME':self.directory.name+'/state'})
        self.env.start()
        self.pulse=FakePulse()
        self.run=patch.object(backend,'run',side_effect=self.pulse)
        self.run.start()
    def tearDown(self):
        self.run.stop(); self.env.stop(); self.directory.cleanup()
    def test_combined_creates_virtual_sink_and_restores_default(self):
        backend.action('audio-multi','combined|speakers,headphones')
        self.assertEqual(backend.preferences()['multiOutput'],
            {'mode':'combined','devices':['speakers','headphones']})
        state=backend.routing_state()
        self.assertEqual(state['mode'],'combined')
        self.assertEqual(state['previousDefault'],'headphones')
        self.assertEqual(self.pulse.default,backend.MULTI_SINK)
        module_id=str(self.pulse.next_id-1)
        self.assertEqual(self.pulse.modules[module_id][0],'module-combine-sink')
        self.assertIn('slaves=speakers,headphones',self.pulse.modules[module_id][1])
        self.assertIn('sink_name=ghost_multi_output',self.pulse.modules[module_id][1])
        self.assertTrue(backend.multi_active())
        loads=self.pulse.loads
        backend.action('audio-multi','combined|speakers,headphones')
        self.assertEqual(self.pulse.loads,loads)
        self.pulse.default='speakers'
        backend.action('audio-multi','combined|speakers,headphones')
        self.assertEqual(self.pulse.loads,loads)
        self.assertEqual(self.pulse.default,backend.MULTI_SINK)
        self.assertEqual(backend.routing_state()['previousDefault'],'speakers')
        backend.action('audio-multi','off|speakers,headphones')
        self.assertEqual(self.pulse.modules,{})
        self.assertEqual(self.pulse.default,'speakers')
        self.assertEqual(backend.preferences()['multiOutput'],
            {'mode':'off','devices':['speakers','headphones']})
        self.assertFalse(backend.multi_active())
    def test_combined_and_mirror_validate_without_touching_audio(self):
        cases=(
            ('combined|speakers','Choose at least two'),
            ('combined|speakers,missing','Selected output device is unavailable'),
            ('combined|speakers,easyeffects_sink','Choose a playback output device'),
            ('combined|speakers,bad name','Invalid output device'),
            ('combined|ghost_multi_output,speakers','Invalid output device'),
            ('mirror|headphones','Choose at least one other'),
            ('mirror|missing','Selected output device is unavailable'),
            ('mirror|','Choose at least one other'),
            ('loud|speakers','Expected off, combined, mirror'),
            ('combined','Expected mode|devices'),
        )
        for value,message in cases:
            with self.subTest(value=value):
                with self.assertRaisesRegex(ValueError,message):backend.action('audio-multi',value)
        self.assertEqual(self.pulse.modules,{})
        self.assertEqual(self.pulse.default,'headphones')
        self.assertEqual(backend.preferences()['multiOutput'],{'mode':'off','devices':[]})
        self.assertFalse(any(call[:2]==['pactl','load-module'] for call in self.pulse.calls))
    def test_mirror_keeps_default_and_links_other_outputs(self):
        backend.action('audio-multi','mirror|speakers,headphones,hdmi')
        self.assertEqual(self.pulse.default,'headphones')
        self.assertEqual(backend.preferences()['multiOutput'],
            {'mode':'mirror','devices':['speakers','headphones','hdmi']})
        modules=list(self.pulse.modules.values())
        self.assertEqual(len(modules),2)
        self.assertTrue(all(name=='module-loopback' for name,_ in modules))
        args='\n'.join(args for _,args in modules)
        self.assertIn('source=headphones.monitor sink=speakers',args)
        self.assertIn('source=headphones.monitor sink=hdmi',args)
        self.assertNotIn('sink=headphones',args)
        self.assertTrue(backend.multi_active())
        backend.action('audio-multi','mirror|speakers')
        self.assertEqual(len(self.pulse.modules),1)
        self.pulse.default='speakers'
        backend.action('audio-multi','off|speakers')
        self.assertEqual(self.pulse.modules,{})
        self.assertEqual(self.pulse.default,'speakers')
        self.assertFalse(backend.multi_active())
    def test_mirror_rolls_back_partial_modules_and_marks_off(self):
        self.pulse.fail_on=2
        with self.assertRaisesRegex(ValueError,'Could not start mirroring'):
            backend.action('audio-multi','mirror|speakers,hdmi')
        self.assertEqual(self.pulse.modules,{})
        self.assertEqual(backend.preferences()['multiOutput'],{'mode':'off','devices':['speakers','hdmi']})
        self.assertEqual(backend.routing_state()['mode'],'off')
    def test_combined_failure_cleans_virtual_default_and_preference(self):
        def run(argv):
            result=self.pulse(argv)
            if argv[1:3]==['set-default-sink',backend.MULTI_SINK]:
                raise ValueError('denied')
            return result
        with patch.object(backend,'run',side_effect=run):
            with self.assertRaisesRegex(ValueError,'Could not create combined output'):
                backend.action('audio-multi','combined|speakers,hdmi')
        self.assertEqual(self.pulse.modules,{})
        self.assertEqual(self.pulse.default,'headphones')
        self.assertEqual(backend.preferences()['multiOutput'],{'mode':'off','devices':['speakers','hdmi']})
        self.assertEqual(backend.routing_state()['mode'],'off')
    def test_off_allows_disconnected_saved_devices(self):
        backend.save(backend.paths()[0],{'multiOutput':{'mode':'combined','devices':['speakers','gone']}})
        backend.action('audio-multi','off|speakers,gone')
        self.assertEqual(backend.preferences()['multiOutput'],
            {'mode':'off','devices':['speakers','gone']})
    def test_missing_modules_make_saved_routing_inactive(self):
        backend.action('audio-multi','combined|speakers,hdmi')
        self.assertTrue(backend.multi_active())
        self.pulse.modules.clear()
        self.assertFalse(backend.multi_active())
        backend.action('audio-multi','combined|speakers,hdmi')
        self.assertEqual(len(self.pulse.modules),1)
        self.assertTrue(backend.multi_active())

class WorkspaceRing(unittest.TestCase):
    def test_empty_desktops_are_included(self):
        self.assertEqual(workspace.choose(1,1,[],3),4)
        self.assertEqual(workspace.choose(5,1,[]),1)
    def test_higher_only_populated(self):
        data=[{'id':6,'windows':0},{'id':8,'windows':2}]
        self.assertEqual(workspace.choose(5,1,data),8)
        self.assertEqual(workspace.choose(8,1,data),1)
    def test_open_empty_higher_can_exit_both_directions(self):
        self.assertEqual(workspace.choose(6,1,[]),1)
        self.assertEqual(workspace.choose(6,-1,[]),5)
    def test_multi_notches_wrap(self):
        self.assertEqual(workspace.choose(1,-1,[],2),4)
        self.assertEqual(workspace.choose(4,1,[],4),3)
    def test_special_workspaces_ignored(self):
        self.assertEqual(workspace.choose(5,1,[{'id':-99,'windows':2}]),1)

class Capture(unittest.TestCase):
    def test_region_and_negative_coordinates(self):
        self.assertEqual(capture.geometry('-1920,12 800x600\n'),'-1920,12 800x600')
    def test_invalid_regions_rejected(self):
        for value in ('0,0 0x1','0,0 -1x2','--help','0,0 5x5\nextra'):
            with self.assertRaises(ValueError):capture.geometry(value)

if __name__=='__main__':unittest.main()
