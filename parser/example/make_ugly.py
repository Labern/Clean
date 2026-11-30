# A made-up 10-page "programming book" in the classic ugly style: nonsense prose, our own code.
from reportlab.pdfgen import canvas
import random
random.seed(11)
W, H = 472, 634
syll = ["lor", "va", "quen", "tir", "bo", "sem", "dra", "plin", "mo", "res", "cal", "tu", "vex", "nor", "fi", "glo", "ter", "ka", "lum", "pri"]
def word(): return "".join(random.choice(syll) for _ in range(random.randint(1, 3)))
def text_line(n=13): return " ".join(word() for _ in range(n))
BLUE = (0, 0, 0.85)

class Book:
    def __init__(self, path):
        self.c = canvas.Canvas(path, pagesize=(W, H)); self.page = 0; self.new_page()
    def new_page(self):
        if self.page: self.c.showPage()
        self.page += 1; self.y = H - 70
        self.c.setFont("Times-Roman", 9); self.c.setFillColorRGB(0, 0, 0)
        if self.page > 2: self.c.drawString(46, H - 40, f"{self.page - 1}     Vorlen Basics")
    def need(self, h):
        if self.y - h < 60: self.new_page()
    def heading(self, t):
        self.need(40); self.y -= 14; self.c.setFont("Times-Bold", 12.9); self.c.setFillColorRGB(0, 0, 0)
        self.c.drawString(46, self.y, t); self.y -= 18
    def para(self, lines=5, inline=True):
        self.need(lines * 12 + 6); self.c.setFont("Times-Roman", 10)
        for i in range(lines):
            x = 46 if i else 58
            words = text_line(12 if i else 11).split()
            if inline and i == 1:
                pre, post = " ".join(words[:5]) + " ", " " + " ".join(words[5:10])
                self.c.setFillColorRGB(0, 0, 0); self.c.drawString(x, self.y, pre); x += self.c.stringWidth(pre, "Times-Roman", 10)
                self.c.setFont("Helvetica-Bold", 8); self.c.setFillColorRGB(*BLUE); code = random.choice(["glorm()", "std::vector", "int", "nums.size()", "auto"])
                self.c.drawString(x, self.y, code); x += self.c.stringWidth(code, "Helvetica-Bold", 8)
                self.c.setFont("Times-Roman", 10); self.c.setFillColorRGB(0, 0, 0); self.c.drawString(x, self.y, post)
            else:
                self.c.setFillColorRGB(0, 0, 0); self.c.drawString(x, self.y, " ".join(words))
            self.y -= 12
        self.y -= 6
    def code(self, lines):
        self.need(len(lines) * 10.5 + 16); self.y -= 4
        for text, indent, comment in lines:
            self.c.setFont("Helvetica-Bold", 8); self.c.setFillColorRGB(*BLUE); self.c.drawString(64 + indent * 14, self.y, text)
            if comment:
                self.c.setFont("Helvetica-Oblique", 8); self.c.drawString(250, self.y, "// " + comment)
            self.y -= 10.5
        self.y -= 10
    def bullets(self, n=3):
        self.c.setFont("Times-Roman", 10); self.c.setFillColorRGB(0, 0, 0)
        for _ in range(n):
            self.need(28); self.c.drawString(52, self.y, "•"); self.c.drawString(62, self.y, text_line(11)); self.y -= 12
            self.c.drawString(62, self.y, text_line(6)); self.y -= 14
        self.y -= 4
    def diagram(self):
        self.need(70); c = self.c; y = self.y - 30; c.setStrokeColorRGB(0, 0, 0); c.setFont("Times-Roman", 9); c.setFillColorRGB(0, 0, 0)
        boxes = [(46, "ugly file"), (156, "glorm"), (266, "lumpri"), (376, "pretty file")]
        for i, (x, label) in enumerate(boxes):
            if i in (1, 2): c.ellipse(x, y, x + 60, y + 18)
            else: c.rect(x, y, 60, 18)
            c.drawCentredString(x + 30, y + 5, label)
            if i < 3: c.line(x + 60, y + 9, boxes[i + 1][0], y + 9); c.line(boxes[i + 1][0] - 5, y + 12, boxes[i + 1][0], y + 9); c.line(boxes[i + 1][0] - 5, y + 6, boxes[i + 1][0], y + 9)
        self.y = y - 20

b = Book("ugly.pdf")
c = b.c
c.setFont("Times-Bold", 19.9); c.drawString(46, H - 90, "Contents"); y = H - 120
entries = [(True, "1 Vorlen Basics", "1"), (False, "1.1 Tirbo", "1"), (False, "1.2 Glormic Values", "2"), (False, "1.3 Plindra Loops", "3"),
           (False, "1.4 Semres and Vexes", "4"), (False, "1.5 Kalum Pointers", "5"), (False, "1.6 Advice", "6")]
for bold, t, p in entries:
    c.setFont("Times-Bold" if bold else "Times-Roman", 10)
    x = 46 if bold else 58; c.drawString(x, y, t)
    if not bold:
        dots = " ." * 40; c.drawString(x + c.stringWidth(t, "Times-Roman", 10) + 6, y, dots[: max(0, 70 - len(t) * 2)])
    c.drawRightString(426, y, p); y -= 14
b.new_page()
c.setFont("Times-Roman", 47.8); c.setFillColorRGB(*BLUE); c.drawString(46, H - 130, "1")
c.setFont("Times-Bold", 19.9); c.setFillColorRGB(0, 0, 0); c.drawString(46, H - 175, "Vorlen Basics")
c.setFont("Times-Italic", 10); c.drawString(240, H - 215, "Plin a tirbo vex, glormic nor lumpri;"); c.drawString(240, H - 227, "sem res kalum dra.")
c.setFont("Times-Roman", 10); c.drawString(300, H - 245, "– A. N. Glorm")
y = H - 290
for t in ["Tirbo", "Glormic Values", "Plindra Loops", "Semres and Vexes", "Kalum Pointers", "Advice"]:
    c.drawString(58, y, "• " + t); y -= 12
b.y = y - 20; b.heading("1.1 Tirbo"); b.para(6)
b.new_page()
b.heading("1.2 Glormic Values"); b.para(5)
b.code([("template<typename T>", 0, ""), ("T glorm(const std::vector<T>& v)", 0, ""), ("{", 0, ""), ("T sum=0;", 1, ""),
        ("for (int i=0; i!=v.size(); ++i)", 1, ""), ("sum+=v[i]*2;", 2, "vexna plorit"), ("return sum;", 1, ""), ("}", 0, "")])
b.para(6); b.code([("auto x=glorm(nums);", 0, "tirbo"), ("std::cout<<x<<'\\n';", 0, "")]); b.para(4)
b.heading("1.3 Plindra Loops"); b.para(4)
b.code([("int count=0;", 0, "start at nor"), ("while(count<10){", 0, ""), ("if(count%2==0) std::cout<<count<<' ';", 1, ""), ("++count;", 1, ""), ("}", 0, "")])
b.para(5); b.bullets(3); b.para(5)
b.diagram(); b.para(5)
b.heading("1.4 Semres and Vexes"); b.para(5)
b.code([("struct Vex {", 0, ""), ("double sem;", 1, "the semres"), ("double lum;", 1, ""), ("double size()const{return sem*lum;}", 1, ""), ("};", 0, "")])
b.para(6); b.code([("Vex v{2.0,3.5};", 0, ""), ("std::cout<<v.size()<<'\\n';", 0, "prints 7")]); b.para(5)
b.heading("1.5 Kalum Pointers"); b.para(5)
b.code([("int x=7;", 0, ""), ("int*p=&x;", 0, "p holds the address of x"), ("int&r=x;", 0, "r is another name for x"), ("*p=8;", 0, "x is now 8"), ("r=9;", 0, "x is now 9")])
b.para(6); b.bullets(2); b.para(6)
b.code([("void bump(int&n){++n;}", 0, ""), ("void show(const std::vector<int>&v)", 0, ""), ("{", 0, ""), ("for(const auto&e:v) std::cout<<e<<' ';", 1, ""), ("}", 0, "")])
b.para(6); b.para(5)
b.heading("1.6 Advice"); b.bullets(5); b.para(4)
while b.page < 10:
    b.para(5); b.code([("auto total=glorm(values);", 0, ""), ("if(total>100) std::cout<<\"tirbo\\n\";", 0, "")])
c.save(); print("pages", b.page)
