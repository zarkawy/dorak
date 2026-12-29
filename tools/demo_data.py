"""Writes made-up Claude sessions into a scratch home folder, for the README pictures."""
import json, os, sys, time, uuid
home, pid = sys.argv[1], int(sys.argv[2])
root = f"{home}/Library/Application Support/Claude/claude-code-sessions/demo"
os.makedirs(root, exist_ok=True); os.makedirs(f"{home}/.claude/sessions", exist_ok=True)
now = time.time() * 1000

def add(title, folder, minutes, ask="", category="", detail="", busy=False, task=None):
    i = f"local_{uuid.uuid4()}"
    d = dict(sessionId=i, cliSessionId=str(uuid.uuid4()), title=title, cwd=f"/demo/{folder}", lastActivityAt=now - minutes * 60000, isArchived=False,
             postTurnSummary=dict(status_category=category, status_detail=detail, needs_action=ask))
    if task: d["scheduledTaskId"] = task
    json.dump(d, open(f"{root}/{i}.json", "w"))
    if busy: json.dump(dict(pid=pid, status="busy", hostSessionId=i), open(f"{home}/.claude/sessions/{i}.json", "w"))

add("صفحة الدفع في المتجر", "coffee-shop", 4, "الصفحة جاهزة ومجرّبة. أنشرها على الموقع ولا تراجعها الأول؟", "blocked")
add("ألوان تطبيق العادات", "habits-app", 26, "عملت 3 تشكيلات ألوان. اختار واحدة عشان أكمل باقي الشاشات.", "blocked")
add("تقرير مبيعات الشهر", "reports", 95, "التقرير خلص. راجع الأرقام قبل ما يتبعت.", "review_ready")
add("نقل المدونة لسيرفر جديد", "blog", 300, "محتاج موافقتك قبل ما أحوّل الدومين.", "blocked")
add("تسريع صفحة البحث", "booking-site", 1, busy=True)
add("ترجمة التطبيق للإنجليزي", "habits-app", 2, busy=True)
for h in (1, 4, 8, 12, 16, 20): add("مراجعة رسايل العملاء", "support", h * 60, task="inbox")
