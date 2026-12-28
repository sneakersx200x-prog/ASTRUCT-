import re

p = '/workspace/ast/deck/lib/l10n/l10n.dart'
s = open(p).read()

head = "  // The results board (the 'boq' page): the six cards, the ten families,\n"
start = s.find(head)
if start != -1:
    # remove the block we inserted earlier: from head to the closing "};\n" that followed it
    end = s.find("\n};\n", start)
    block = s[start:end]
    s = s[:start] + s[end + 1:]
    open('/tmp/inserted_block.txt', 'w').write(block)
    print("removed earlier insert, lines:", block.count("\n"))
    open(p, 'w').write(s)

# now find the _ar map and insert before its closing brace
s = open(p).read()
anchor = "const Map<String, String> _ar = {"
i = s.index(anchor)
j = s.index("\n};\n", i)
block = open('/tmp/inserted_block.txt').read()
s = s[:j] + "\n" + block.rstrip("\n") + s[j:]
open(p, 'w').write(s)
print("re-inserted inside _ar before line", s[:j].count("\n") + 1)
