# SkillForge — A Decentralized Skill-Based Reward System 

SkillForge is an on-chain learning ecosystem where users earn **SkillTokens (SKL)** by completing learning tasks and challenges within different modules (like a Solidity learning module, or any other skill-based course).

Each module can reward users with tokens and ETH, track their sessions, and report their progress back to the main **SkillForge Manager**, which keeps a leaderboard of top learners.

---

## Features

- **SkillToken (SKL):**  
  ERC-20–like token that represents users’ skill achievements. Minted when users complete verified tasks.

- **SkillForge (Manager Contract):**  
  The main hub that manages modules, records user progress, ranks users, and handles funding distribution.

- **Modules (e.g., SolidityModule):**  
  Independent contracts that represent specific learning areas.  
  They record time spent, reward tokens, and optionally send ETH bonuses.

- **Modular Design:**  
  Anyone can build their own custom learning module and register it with the SkillForge ecosystem.

- **Leaderboard & Pagination:**  
  SkillForge can list top learners and paginate data efficiently for scalability.

---

##  Contract Structure

| Contract | Purpose |
|-----------|----------|
| **SkillToken** | Manages token minting, balances, and permissions. |
| **SkillForge** | Acts as the ecosystem manager — registers modules, tracks points, and ranks users. |
| **BaseModule** | Abstract base for all modules — handles session recording and ETH funding. |
| **SolidityModule** | Example implementation of a module for Solidity learning, integrated with SkillForge. |
| **SkillLib** | Utility library for token conversions and safe calculations. |

---

##  How It Works

1. **Admin Deploys SkillForge & SkillToken**
   - SkillToken is deployed first.
   - SkillForge is deployed with the token’s address.

2. **Modules Are Registered**
   - Admin creates new modules like `SolidityModule` and registers them in SkillForge.

3. **Users Complete Tasks**
   - Each completion is recorded by the module, rewarding users with SkillTokens and (optionally) ETH.

4. **Leaderboard & Progress**
   - SkillForge tracks total points per user, allowing a global leaderboard.

---

##  Tokenomics

| Property | Value |
|-----------|--------|
| Token Name | SkillToken |
| Symbol | SKL |
| Decimals | 18 |
| Minting Rights | Module contracts authorized by SkillForge |

---

## 🛠️ Deployment Steps

1. Deploy `SkillToken`
2. Deploy `SkillForge` with `SkillToken` address
3. Deploy a `SolidityModule` (or another module) with both addresses
4. Register the module using `registerModule()` in SkillForge
5. Fund modules with ETH (optional)
6. Users call `completeTask()` from module contracts

---

##  Example Use Case

Imagine a decentralized coding bootcamp:
- Each course (Solidity, Frontend, AI, etc.) is a **module**.
- Students complete challenges verified on-chain.
- The system rewards SkillTokens based on time/effort.
- SkillForge keeps track of top learners — fully transparent and immutable.

---

##  Security Notes
- All critical actions are restricted to owner or module admins.
- ETH transfers are handled safely using low-level calls.
- Token minting is only allowed for verified modules.

---

##  Future Ideas
- NFT badges for completed milestones  
- Cross-module rewards  
- Governance system for community module approval  
- Skill marketplace integration  

---

## 📄 License
This project is licensed under the **MIT License** — feel free to use, modify, and expand it.

---

##  Author
Created by Yonas Birhanu — exploring decentralized education and gamified learning.
