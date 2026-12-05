import importlib.util, pathlib, tempfile, unittest
spec=importlib.util.spec_from_file_location('detect',pathlib.Path(__file__).parents[1]/'tools/detect.py'); d=importlib.util.module_from_spec(spec);spec.loader.exec_module(d)
class DetectionTests(unittest.TestCase):
    def test_empty(self):
        with tempfile.TemporaryDirectory() as tmp:
            r=d.collect(pathlib.Path(tmp)); self.assertEqual(r['touchpad_candidates'],[]); self.assertEqual(r['acpi_candidates'],[])
    def test_mock_amd_touchpad(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=pathlib.Path(tmp)
            def put(rel,txt):
                x=p/rel;x.parent.mkdir(parents=True,exist_ok=True);x.write_text(txt)
            put('sys/bus/acpi/devices/AMDI0010:00/hid','AMDI0010');put('sys/bus/acpi/devices/ELAN9999:00/modalias','acpi:ELAN9999:PNP0C50:');put('sys/bus/hid/devices/0018:04F3:9999.0001/uevent','HID_ID=0018:000004F3:00009999\nHID_NAME=ELAN mock touchpad\nHID_UNIQ=secret\n');put('sys/bus/hid/devices/0018:04F3:9999.0001/report_descriptor','mock');put('sys/class/input/event4/device/name','ELAN mock touchpad');put('sys/class/input/event4/device/id/bustype','0018');put('sys/class/input/event4/device/capabilities/abs','123');put('sys/class/dmi/id/product_serial','secret')
            r=d.collect(p); self.assertEqual(len(r['acpi_candidates']),2);self.assertEqual(len(r['touchpad_candidates']),1);self.assertEqual(r['touchpad_candidates'][0]['event'],'/dev/input/event4');self.assertNotIn('secret',str(r));self.assertEqual(r['hid_candidates'][0]['report_descriptor_bytes'],4)
    def test_unrelated_mouse_not_touchpad(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=pathlib.Path(tmp); x=p/'sys/class/input/event2/device/name'; x.parent.mkdir(parents=True);x.write_text('USB mouse');self.assertEqual(d.collect(p)['touchpad_candidates'],[])
if __name__=='__main__':unittest.main(verbosity=2)
