from playwright.sync_api import sync_playwright
from pathlib import Path
import os, tempfile
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parent
_temp = tempfile.TemporaryDirectory()
out=Path(_temp.name)
with sync_playwright() as pw:
 binary=os.environ.get("KOA_CHROMIUM_BINARY")
 b=pw.chromium.launch(headless=True,executable_path=binary,args=["--no-sandbox","--no-zygote"] if binary else [])
 p=b.new_page(viewport={"width":1200,"height":920},device_scale_factor=1)
 errors=[];p.on("pageerror",lambda e: errors.append(str(e)))
 p.goto((root/"prototype.html").as_uri())
 def snap(name):
  p.locator("#device").screenshot(path=str(out/(name+".png")))
 def check(cond,msg):
  assert cond,msg
  print("PASS",msg)
 check(p.locator(".pair").count()==3,"three original sentences")
 check("I want to explore the city." not in p.locator("#content").inner_text(),"reverse practice starts unrevealed")
 snap("hint-0")
 p.locator(".pair").nth(0).get_by_role("button",name="Hint ›").click()
 check("Someone wants" in p.locator(".pair").nth(0).inner_text(),"tap gives only a hint")
 check("I want to explore" not in p.locator(".pair").nth(0).inner_text(),"hint does not disclose translation")
 snap("hint-1")
 p.locator(".pair").nth(0).get_by_role("button",name="Show translation ›").click()
 check("I want to explore" in p.locator(".pair").nth(0).inner_text(),"reveal one translation")
 check("I'm cold" not in p.locator(".pair").nth(1).inner_text(),"other sentences remain hidden")
 snap("hint-2")
 # drag phrase precisely
 a=p.locator('.word[data-s="1"][data-i="3"]').bounding_box()
 z=p.locator('.word[data-s="1"][data-i="4"]').bounding_box()
 p.mouse.move(a["x"]+a["width"]/2,a["y"]+a["height"]/2);p.mouse.down()
 p.mouse.move(z["x"]+z["width"]/2,z["y"]+z["height"]/2,steps=6)
 snap("phrase-0")
 p.mouse.up()
 check(p.locator("#overlay").is_visible(),"drag opens a card")
 check("tengo frío" in p.locator("#overlay h2").inner_text(),"phrase not individual word")
 check("I'm cold" in p.locator("#overlay").inner_text(),"contextual phrase gloss")
 snap("phrase-1")
 p.locator("#overlay").get_by_role("button",name="Close",exact=True).click()
 # word lookup after drag and opt-in remember
 p.wait_for_timeout(250)
 p.locator('.word[data-s="2"][data-i="0"]').click()
 check(p.locator("#overlay h2").inner_text()=="pido","tap still looks up a single word")
 p.locator("#overlay").get_by_role("button",name="Remember",exact=True).click()
 check("Remembered" in p.locator("#overlay").inner_text(),"remember a word locally")
 p.locator("#overlay").get_by_role("button",name="Close",exact=True).click()
 p.locator("#quickDemo").click()
 check("3 due" in p.locator(".review-link").inner_text(),"saved word is in the review queue")
 snap("review-0")
 p.locator(".review-link").click()
 check("quiero explorar" in p.locator("#content").inner_text(),"standalone review opens")
 snap("review-1")
 p.get_by_role("button",name="Reveal answer").click()
 check("I want to explore" in p.locator("#content").inner_text(),"answer revealed")
 snap("review-2")
 p.get_by_role("button",name="Again",exact=True).click()
 check("tengo frío" in p.locator("#content").inner_text(),"again moves item to back")
 for i in range(3):
  p.get_by_role("button",name="Reveal answer").click()
  p.get_by_role("button",name="Got it").click()
 check("All caught up" in p.locator("#content").inner_text(),"review session can finish")
 p.get_by_role("button",name="Done",exact=True).click()
 check("0 due" in p.locator(".review-link").inner_text(),"completed items not due in this session")
 p.locator("#forwardDemo").click()
 check("I want to explore" in p.locator("#content").inner_text() and "Quiero explorar" in p.locator("#content").inner_text(),"forward pairs remain available")
 p.locator(".word").first.click()
 check(p.locator("#overlay").is_visible(),"tap works in forward, too")
 p.locator("#overlay").get_by_role("button",name="Close",exact=True).click()
 p.locator('.word[data-s="0"][data-i="0"]').click(modifiers=["Shift"])
 p.locator('.word[data-s="0"][data-i="1"]').click(modifiers=["Shift"])
 check("quiero explorar" in p.locator("#overlay h2").inner_text(),"keyboard-assisted range selection")
 p.locator("#overlay").get_by_role("button",name="Close",exact=True).click()
 check(not errors,"no JavaScript errors")
 mobile=b.new_page(viewport={"width":393,"height":852},is_mobile=True,has_touch=True,device_scale_factor=1)
 mobile.goto((root/"prototype.html").as_uri())
 check(mobile.evaluate("document.documentElement.scrollWidth <= innerWidth"),"mobile layout does not overflow horizontally")
 mobile.locator('.word[data-s="0"][data-i="0"]').tap()
 check(mobile.locator("#overlay").is_visible(),"mobile word tap opens card")
 mobile.close()
 b.close()
# Compose actual browser-rendered prototype captures with neutral labels.
font_path="/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"
bold_path="/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"
if not Path(font_path).exists():
 font_path="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
 bold_path="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def f(sz,b=False):return ImageFont.truetype(bold_path if b else font_path,sz)
def sheet(title,subtitle,states,name):
 cell_w=455;gap=35;dev_h=round(cell_w*770/568);margin=42
 width=margin*2+len(states)*cell_w+(len(states)-1)*gap;height=dev_h+205
 im=Image.new("L",(width,height),234);d=ImageDraw.Draw(im)
 d.text((margin,21),title,font=f(30,True),fill=20)
 d.text((margin,65),subtitle,font=f(17),fill=65)
 for i,(state,cap,desc) in enumerate(states):
  x=margin+i*(cell_w+gap);y=113
  shot=Image.open(out/(state+".png")).convert("L").resize((cell_w,dev_h),Image.Resampling.LANCZOS)
  im.paste(shot,(x,y))
  d.text((x,y+dev_h+17),cap,font=f(20,True),fill=20)
  d.text((x,y+dev_h+47),desc,font=f(14),fill=65)
 im.save(root/name,optimize=True)
sheet("01 · Progressive hints","One secondary line per sentence. No extra permanent controls.",[
 ("hint-0","Start with Spanish","Every sentence has its own optional hint."),
 ("hint-1","Get a nudge","A meaning cue, not a full translation."),
 ("hint-2","Reveal only if needed","The other sentences stay in practice mode.")],"01-progressive-hints.png")
sheet("02 · Phrase lookup","Keep the ordinary word interaction. Extend the selection to ask about a phrase.",[
 ("phrase-0","Select two or more words","Proposed device gesture: hold and drag."),
 ("phrase-1","Contextual explanation","Same word card; no new reading toolbar.")],"02-phrase-lookup.png")
sheet("03 · Standalone review","One entry in KOAssistant Quick Actions, with the same existing word cards.",[
 ("review-0","Quick Actions","Only one new entry, with a due count."),
 ("review-1","One item at a time","Recall the meaning before revealing it."),
 ("review-2","Self-check","Again or Got it; no external app.")],"03-standalone-review.png")
