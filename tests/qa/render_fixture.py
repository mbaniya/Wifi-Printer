"""Independent rendering of the unchanged supplied QA PDF fixture."""
import fitz

doc = fitz.open("fixture.pdf")
assert len(doc) == 2
for page, dimensions, rgb in zip(doc, [(50, 100), (100, 50)], [(255, 0, 0), (0, 0, 255)]):
    rendered = page.get_pixmap()
    assert (rendered.width, rendered.height) == dimensions
    assert max(abs(a - b) for a, b in zip(rendered.pixel(25, 25), rgb)) < 5
print("PASS actual JPEG PDF rendering, dimensions, page order and sampled colours")
