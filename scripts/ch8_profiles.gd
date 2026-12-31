extends RefCounted
const ITEMS = {
  "papillon_sucette": {
    "id": "papillon_sucette",
    "nom": "Papillon sucette",
    "role": "creature",
    "medium": "air",
    "speed": 1.4,
    "range": 4,
    "retreat": 3,
    "rest": "hover",
    "move": "fly",
    "alert": "hover",
    "flee": "fly",
    "interact": "hover",
    "description": "Papillon volant, léger et curieux.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    }
  },
  "tortue_chocolat": {
    "id": "tortue_chocolat",
    "nom": "Tortue marine chocolatée",
    "role": "creature",
    "medium": "water",
    "speed": 0.8,
    "range": 3,
    "retreat": 2.5,
    "rest": "swim_idle",
    "move": "swim",
    "alert": "tuck",
    "flee": "swim",
    "interact": "look",
    "description": "Tortue nageuse, calme et prudente.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    }
  },
  "serpent_reglisse": {
    "id": "serpent_reglisse",
    "nom": "Serpent réglisse",
    "role": "creature",
    "medium": "ground",
    "speed": 1.2,
    "range": 3.5,
    "retreat": 3,
    "rest": "idle",
    "move": "crawl",
    "alert": "look",
    "flee": "crawl",
    "interact": "look",
    "description": "Serpent rampant, discret et prudent.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    }
  },
  "lapin_guimauve": {
    "id": "lapin_guimauve",
    "nom": "Lapin guimauve",
    "role": "creature",
    "medium": "ground",
    "speed": 1.4,
    "range": 4,
    "retreat": 3,
    "rest": "idle",
    "move": "walk",
    "alert": "look",
    "flee": "run",
    "interact": "wave",
    "description": "Lapin sociable, vif et bondissant.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    }
  },
  "dragon_fraise": {
    "id": "dragon_fraise",
    "nom": "Dragon fraise Tagada",
    "role": "creature",
    "medium": "air",
    "speed": 2.1,
    "range": 5,
    "retreat": 4,
    "rest": "idle",
    "move": "fly",
    "alert": "hover",
    "flee": "fly",
    "interact": "look",
    "description": "Dragon volant, curieux et protecteur.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    }
  },
  "patissier_magique": {
    "id": "patissier_magique",
    "nom": "Pâtissier magique",
    "role": "quest_npc",
    "medium": "ground",
    "speed": 0,
    "range": 0,
    "retreat": 0,
    "rest": "idle",
    "move": "walk",
    "alert": "wave",
    "flee": "idle",
    "interact": "point",
    "description": "Donneur de quête des trois bonbons.",
    "chapter": 8,
    "schema": "CHK-BT-2.0",
    "behavior_tree": {
      "type": "selector",
      "children": [
        {
          "condition": "quest_interaction",
          "action": "interact"
        },
        {
          "condition": "danger_near",
          "action": "flee"
        },
        {
          "condition": "player_near",
          "action": "alert"
        },
        {
          "condition": "patrol_due",
          "action": "move"
        },
        {
          "condition": "always",
          "action": "rest"
        }
      ]
    },
    "quest": {
      "id": "CH8_3_BONBONS",
      "required": 3,
      "items": [
        "CH8_CANDY_01",
        "CH8_CANDY_02",
        "CH8_CANDY_03"
      ],
      "chapter": 8
    }
  }
}
