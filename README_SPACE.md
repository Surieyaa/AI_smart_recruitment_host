---
title: AI Smart Recruitment System
emoji: 🧠
colorFrom: indigo
colorTo: yellow
sdk: docker
app_port: 7860
pinned: false
---

# AI Smart Recruitment System

BERT-powered resume screening: Sentence-BERT semantic matching, ATS
scoring, skill-gap analysis, AI-generated interview questions, a voice
mock interview, and a recruiter dashboard — all in one Flask app.

Sign up as HR at `/hr/signup`, post a role, then apply to it as a
candidate to see the full pipeline (resume parsing → semantic
matching → ATS score → ranking → interview questions).

**Note:** this Space's filesystem is ephemeral — data resets whenever
the Space sleeps or rebuilds. This is a live demo, not a persistent
production deployment.

Built with: Flask, Sentence-BERT (`all-MiniLM-L6-v2`), PyMuPDF, ReportLab.
