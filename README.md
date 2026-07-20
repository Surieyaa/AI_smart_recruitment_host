# AI Smart Recruitment System — Flask Edition

An end-to-end AI-powered recruitment platform: resume parsing, Sentence-BERT
semantic skill matching, ATS scoring, skill-gap analysis, candidate ranking,
AI resume summaries, AI-generated HR/technical interview questions, a
browser-based voice mock interview, a recruiter analytics dashboard,
email + calendar interview scheduling, and PDF performance reports.

## 1. Setup

```bash
python3 -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate

pip install -r requirements.txt
```

First run will download the Sentence-BERT model (`all-MiniLM-L6-v2`, ~90MB)
from Hugging Face — make sure you have internet access the first time. If it
can't reach the internet, the app automatically falls back to TF-IDF
similarity so it still runs (see `utils/matcher.py`).

## 2. Run

```bash
python3 app.py
```

Visit **http://localhost:5000**. A SQLite database is created automatically
at `instance/recruitment.db` on first run.

## 3. Walkthrough

1. Go to **Post a Job** → sign up as HR → create a job. Required skills are
   auto-detected from the description.
2. Copy the **Apply link** shown on the job detail page (or visit
   `/jobs` as a candidate) and upload a resume (PDF/DOCX/TXT).
3. The candidate is redirected to a **Results** page with their ATS score,
   sub-score breakdown, skill-gap analysis, and an AI resume summary.
4. From there they can take a **Voice Mock Interview** (uses the browser's
   Web Speech API — Chrome/Edge recommended) which scores each spoken
   answer's relevance.
5. Back on the HR side, the **Job Detail** page shows every candidate
   ranked by ATS score, with charts, status management, interview
   scheduling (sends an email if SMTP env vars are set, and always
   generates a downloadable `.ics` calendar invite), and one-click PDF
   report downloads.

## 4. Optional: real LLM-generated questions/summaries

By default, interview questions come from a curated template bank and
resume summaries use an offline Sentence-BERT centrality method — so the
app works with **zero API keys**. To plug in a real LLM (OpenAI or Groq):

```bash
export LLM_PROVIDER=openai
export OPENAI_API_KEY=sk-...
pip install openai
```

or

```bash
export LLM_PROVIDER=groq
export GROQ_API_KEY=gsk-...
pip install groq
```

See `utils/llm.py`.

## 5. Optional: email sending

Interview scheduling always produces a downloadable `.ics` calendar file.
To also send an email notification, set:

```bash
export SMTP_HOST=smtp.gmail.com
export SMTP_PORT=587
export SMTP_USER=you@gmail.com
export SMTP_PASSWORD=your-app-password
```

## 6. Project structure

```
app.py                  Flask routes (all endpoints)
database.py              SQLAlchemy models (HRUser, Job, Candidate, Application)
utils/
  skills_data.py          Skill taxonomy used for parsing, matching, questions
  parser.py               Resume text extraction + info extraction (PyMuPDF)
  matcher.py               Sentence-BERT semantic matching + ATS scoring
  summarizer.py            Embedding-centrality AI resume summary
  questions.py              HR + technical interview question generation
  llm.py                    Optional hosted-LLM hook (OpenAI/Groq)
  pdf_report.py             ReportLab PDF report generator
  scheduler.py              .ics calendar invite + SMTP email
templates/                Jinja2 HTML (dark "neural network" themed UI)
static/css/style.css       Design tokens, animations, glassmorphism
static/js/main.js           Node-network canvas, score rings, dropzone, mic UI
```

## 7. Deploying to Render (free tier)

This repo is set up to deploy on Render's **free** web service plan — no
credit card required. `render.yaml` is already configured for it, using
a **lightweight build** (see below) so it fits Render free's 512MB RAM.

**Steps (Blueprint — recommended, one click):**
1. Push this folder to a GitHub repo.
2. In Render: **New → Blueprint**, connect the repo. Render reads
   `render.yaml` and sets everything up automatically — free plan,
   build command, start command, auto-generated `SECRET_KEY`.
3. Click **Apply**. First deploy takes a couple of minutes.
4. Once live, open the URL Render gives you and sign up for an HR
   account at `/hr/signup`.

**Manual setup instead of Blueprint** (New → Web Service, connect repo):
- Build Command: `pip install -r requirements-lite.txt`
- Start Command: `gunicorn app:app --bind 0.0.0.0:$PORT --workers 1 --threads 2 --timeout 120`
- Instance Type: **Free**
- Env vars: `SECRET_KEY` = any long random string, `DISABLE_BERT` = `1`

**Why "lightweight" / what `DISABLE_BERT` does:**
Render free gives you 512MB RAM. Loading real Sentence-BERT
(`torch` + `sentence-transformers`) at runtime uses 300-400MB+ on its
own just from importing the libraries — before even loading model
weights — which reliably OOM-crashes on free instances (you'll see
`Ran out of memory (used over 512MB)` in the Render logs if this
happens). `requirements-lite.txt` skips installing `torch`/
`sentence-transformers` entirely, and `DISABLE_BERT=1` tells
`utils/matcher.py` to never even try importing them, falling back to
a TF-IDF-based semantic similarity (`scikit-learn`) instead — a real,
working similarity model, just not BERT-based. Every other feature
(resume parsing, ATS scoring, skill-gap analysis, ranking, question
generation, PDF reports) works identically either way. Tested locally
under gunicorn: worker RAM stays around 90-220MB through a full
resume-upload request, well within the 512MB limit.

**If you want real Sentence-BERT** (more accurate semantic matching):
you need more RAM than Render free offers. Either run locally (see
sections 1-2 above — full BERT is the default there), or upgrade this
Render service to a paid plan (Starter/Standard have more RAM headroom,
though still worth testing), then switch the Build Command back to
`pip install -r requirements.txt && python3 -c "from sentence_transformers import SentenceTransformer; SentenceTransformer('all-MiniLM-L6-v2')"`
and remove/set `DISABLE_BERT` to `0`.

**What "free" also means here — two more tradeoffs:**
- **No persistent disk.** Free web services have an ephemeral
  filesystem, so the SQLite database, uploaded resumes, and generated
  PDF reports are all wiped on every redeploy, restart, *or spin-down*
  (see next point). For a portfolio demo link this is usually fine —
  just know that HR accounts/jobs you create today won't survive past
  the next spin-down.
- **Spins down after 15 minutes of no traffic.** The next visitor
  triggers a cold start (well under a minute with the lightweight
  build, since there's no torch import to wait on) before the page
  loads. This is normal free-tier behavior, not a bug.

**If you want data to persist** (so accounts/jobs survive spin-downs):
persistent disks require a paid plan (Starter or above). At that
point, set `plan: starter` in `render.yaml`, add a `DATA_DIR=/var/data`
env var, and attach a disk mounted at `/var/data` — the app already
reads `DATA_DIR` (defaults to the project folder if unset) and will
automatically store the DB/uploads/reports there instead.

**Notes:**
- `--workers 1` is intentional: keeps a single process's worth of
  memory footprint regardless of which requirements file you use.
- Passwords are stored in plaintext in this demo (`database.py`,
  `HRUser.password`) — fine for local/demo use, but hash them with
  `werkzeug.security.generate_password_hash` before using this for
  anything real.

Deploying elsewhere (Railway, PythonAnywhere, AWS Elastic Beanstalk,
your own server behind nginx) works the same way — it's a standard
Flask + gunicorn app. Just set `SECRET_KEY` and, if you want
persistence, `DATA_DIR` pointed at a writable, persistent path.

## 8. Training / exploring the DL pipeline in Colab

See `AI_Smart_Recruitment_Colab.ipynb` — it walks through resume parsing,
Sentence-BERT embeddings, ATS scoring and skill-gap analysis on sample data,
so you can experiment with the model before/alongside the Flask app.
