import com.android.aapt.Resources.XmlAttribute;
import com.android.aapt.Resources.XmlElement;
import com.android.aapt.Resources.XmlNode;
import java.nio.file.Files;
import java.nio.file.Path;

class StartupAuthority {
    private static final String ANDROID = "http://schemas.android.com/apk/res/android";

    private static boolean isAttribute(XmlAttribute attr, String name) {
        return attr.getNamespaceUri().equals(ANDROID) && attr.getName().equals(name);
    }

    private static int repair(XmlNode.Builder node, String pkg) {
        if (!node.hasElement()) return 0;
        XmlElement.Builder element = node.getElementBuilder();
        if (element.getName().equals("provider") && element.getAttributeList().stream().anyMatch(
                attr -> isAttribute(attr, "name") && attr.getValue().equals("androidx.startup.InitializationProvider"))) {
            for (XmlAttribute.Builder attr : element.getAttributeBuilderList()) {
                if (!isAttribute(attr.build(), "authorities")) continue;
                if (!attr.getValue().equals(pkg + ".fileprovider"))
                    throw new IllegalArgumentException("Unexpected startup provider authority");
                String authority = pkg + ".androidx-startup";
                attr.setValue(authority);
                if (attr.hasCompiledItem()) {
                    if (!attr.getCompiledItem().hasStr()) throw new IllegalArgumentException("Expected string authority");
                    attr.getCompiledItemBuilder().getStrBuilder().setValue(authority);
                }
                return 1;
            }
        }
        int changed = 0;
        for (XmlNode.Builder child : element.getChildBuilderList()) changed += repair(child, pkg);
        return changed;
    }

    public static void main(String[] args) throws Exception {
        Path manifest = Path.of(args[0]);
        XmlNode.Builder root = XmlNode.parseFrom(Files.readAllBytes(manifest)).toBuilder();
        if (repair(root, args[1]) != 1) throw new IllegalArgumentException("Expected one startup provider");
        Files.write(manifest, root.build().toByteArray());
    }
}
