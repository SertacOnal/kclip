import importlib.util
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET
spec=importlib.util.spec_from_file_location('sparkle_feed',Path(__file__).resolve().parents[2]/'scripts/sparkle-feed.py')
feed=importlib.util.module_from_spec(spec);spec.loader.exec_module(feed)


class FeedTests(unittest.TestCase):
    def test_feed_pins_bundle_build_and_immutable_github_asset(self):
        root=ET.fromstring(feed.feed_xml('0.1.3',4,1234,'signed-test'))
        ns={'sparkle':feed.NAMESPACE}
        self.assertEqual(root.findtext('channel/sparkle:bundleIdentifier',namespaces=ns),'local.kclip')
        self.assertEqual(root.findtext('channel/item/sparkle:version',namespaces=ns),'4')
        self.assertEqual(root.findtext('channel/item/sparkle:shortVersionString',namespaces=ns),'0.1.3')
        enclosure=root.find('channel/item/enclosure')
        self.assertEqual(enclosure.attrib['url'],'https://github.com/SertacOnal/kclip/releases/download/v0.1.3/kclip-0.1.3-arm64.zip')
        self.assertEqual(enclosure.attrib['{'+feed.NAMESPACE+'}edSignature'],'signed-test')
        self.assertEqual(enclosure.attrib['length'],'1234')

    def test_xml_values_are_escaped(self):
        root=ET.fromstring(feed.feed_xml('0.1.3',4,1,'<&"'))
        self.assertEqual(root.find('channel/item/enclosure').attrib['{'+feed.NAMESPACE+'}edSignature'],'<&"')


if __name__=='__main__': unittest.main()
