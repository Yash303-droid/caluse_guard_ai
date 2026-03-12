# 🛡️ ClauseGuard AI
**Your personal AI lawyer in your pocket.** Built for a 4-Hour Solo Hackathon Sprint by Lord Yash.

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini%202.5%20Flash-8E75B2?style=for-the-badge&logo=google&logoColor=white)
![Dart](https://img.shields.io/badge/dart-%230175C2.svg?style=for-the-badge&logo=dart&logoColor=white)

---

## 🚨 The Problem
Nobody reads the Terms & Conditions. Whether it's a predatory rental agreement, a tricky job offer, or a gym subscription, everyday consumers blindly sign away their rights because legal jargon is intentionally dense and terrifying.

## 💡 The Solution: ClauseGuard
ClauseGuard uses Google's natively multimodal **Gemini 2.5 Flash** model to act as a ruthless consumer protection lawyer. Just snap a photo of a contract, and the app instantly extracts the text, analyzes the semantic meaning, and highlights the "trap" clauses in plain English.

---

## ✨ Core Features
* **📸 Multimodal Scanning:** No clunky OCR required. Feeds raw images directly to Gemini for instant comprehension.
* **📊 Dynamic Risk Dashboard:** Automatically calculates a safety score (0-100) based on the severity of the hidden clauses.
* **🚦 Color-Coded UX:** Clauses are categorized into 🔴 **High Risk (Dealbreakers)**, 🟡 **Medium Risk (Warnings)**, and 🟢 **Low Risk (Standard)**.
* **✉️ The Auto-Negotiator:** Found a red flag? Tap one button, and Gemini instantly drafts a polite, professional pushback email for you to send to the landlord or HR manager.
* **🔍 Custom UI Animations:** Features a mathematically generated "Hovering Lens" animation built natively in Flutter using sine/cosine waves for a premium loading experience.

---

## 🧠 System Architecture

```mermaid
graph TD
    A[User Device] -->|Snap Photo| B[Flutter Interface]
    B -->|Base64 Image + Prompt| C[Gemini 2.5 Flash API]
    C -->|Semantic Reasoning| D{Risk Analyzer}
    D -->|JSON Output| E[Local Dart Logic]
    E -->|Point Deduction| F[Overall Risk Score]
    E -->|UI Rendering| G[Color-Coded Dashboard]
    G -->|User Taps Red Flag| H[Negotiation Engine]
    H -->|Gemini API| I[Professional Email Draft]
