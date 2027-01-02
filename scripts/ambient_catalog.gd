extends RefCounted
# Exact original models prepared for this game, not its five rescue creatures.
const ROOT := "res://assets/ambiance/"
const PEOPLE := [
    [["CH1-Famille-Sylve-Adele-Herboriste-Anime.glb","Herboriste",1.66,"work"],["CH1-Famille-Sylve-Gabin-Grand-Pere-Anime.glb","Forestier",1.73,"family_chat"],["CH1-Famille-Sylve-Lina-Jeune-Apprentie-Anime.glb","Apprentie",1.43,"look_around"]],
    [["CH2-Famille-Rives-Idris-Batelier-Anime.glb","Batelier",1.77,"work"],["CH2-Famille-Rives-Maya-Artisane-Anime.glb","Artisane des rives",1.65,"family_chat"],["CH2-Famille-Rives-Sami-Jeune-Matelot-Anime.glb","Matelot",1.44,"carry"]],
    [["CH3-Famille-Lanterne-Elsa-Jeune-Voyageuse-Anime.glb","Voyageuse",1.48,"look_around"],["CH3-Famille-Lanterne-Luc-Voyageur-Anime.glb","Explorateur",1.78,"family_chat"],["CH3-Famille-Lanterne-Nora-Botaniste-Anime.glb","Botaniste nocturne",1.68,"work"]],
    [["CH4-Famille-Arcanes-Elias-Libraire-Anime.glb","Libraire",1.78,"work"],["CH4-Famille-Arcanes-Iris-Couturiere-Anime.glb","Couturière",1.68,"family_chat"],["CH4-Famille-Arcanes-Noe-Jeune-Ecolier-Anime.glb","Écolier",1.43,"carry"]],
    [["CH5-Famille-Dunes-Amir-Jeune-Aide-Anime.glb","Aide de caravane",1.46,"carry"],["CH5-Famille-Dunes-Leila-Tisserande-Anime.glb","Tisserande",1.66,"work"],["CH5-Famille-Dunes-Malik-Marchand-Anime.glb","Marchand",1.78,"family_chat"],["CH5-Ambiance-Caravanier-des-Dunes-Anime.glb","Caravanier",1.81,"look_around"]],
    [["CH4-Famille-Arcanes-Elias-Libraire-Anime.glb","Erudit de l’Olympe",1.78,"work"],["CH5-Famille-Dunes-Leila-Tisserande-Anime.glb","Pèlerine",1.66,"family_chat"],["CH4-Famille-Arcanes-Iris-Couturiere-Anime.glb","Artisane du temple",1.68,"look_around"]]
]
# file, role, displayed height, habitat, speed (metres/second), radius
const FAUNA := [
    [["CH1-Faune06-01-Lucane-du-Chene-Anime.glb","Lucane du chêne",.20,"ground",.52,2.4],["CH1-Faune06-02-Mante-des-Fougeres-Anime.glb","Mante des fougères",.27,"ground",.40,2.4],["CH1-Faune06-03-Luciole-Emeraude-Anime.glb","Luciole émeraude",.22,"fly",1.3,4.0],["CH1-Faune06-04-Lapin-des-Trefles-Anime.glb","Lapin des trèfles",.71,"ground",1.8,5.0],["CH1-Faune06-05-Limace-de-Rosee-Anime.glb","Limace de rosée",.18,"ground",.15,1.3]],
    [["CH2-Faune06-01-Hydrometre-Azur-Anime.glb","Hydromètre azur",.23,"water",.95,3.8],["CH2-Faune06-02-Dytique-Turquoise-Anime.glb","Dytique turquoise",.23,"water",.72,3.1],["CH2-Faune06-03-Ecrevisse-des-Sources-Anime.glb","Écrevisse des sources",.31,"water",.65,2.8],["CH2-Faune06-04-Canard-des-Roseaux-Anime.glb","Canard des roseaux",.76,"water",1.25,4.8],["CH2-Faune06-05-Anguille-Nacree-Anime.glb","Anguille nacrée",.35,"water",1.45,4.6]],
    [["CH3-Faune06-01-Chauve-Souris-de-Cendre-Anime.glb","Chauve-souris de cendre",.47,"fly_high",2.5,6.0],["CH3-Faune06-02-Mouche-Spectrale-Anime.glb","Mouche spectrale",.23,"fly",1.4,3.6],["CH3-Faune06-03-Hanneton-Funebre-Anime.glb","Hanneton funèbre",.26,"ground",.48,2.5],["CH3-Faune06-04-Rat-des-Ruines-Anime.glb","Rat des ruines",.42,"ground",1.65,4.9],["CH3-Faune06-05-Crapaud-des-Brumes-Anime.glb","Crapaud des brumes",.39,"ground",.80,3.0]],
    [["CH4-Faune06-01-Fourmi-Runique-Anime.glb","Fourmi runique",.16,"ground",.56,2.0],["CH4-Faune06-02-Coccinelle-Email-Anime.glb","Coccinelle émail",.19,"ground",.48,2.1],["CH4-Faune06-03-Grillon-de-Verre-Anime.glb","Grillon de verre",.24,"ground",.80,2.8],["CH4-Faune06-04-Furet-Saphir-Anime.glb","Furet saphir",.55,"ground",1.8,4.5],["CH4-Faune06-05-Papillon-Prismatique-Anime.glb","Papillon prismatique",.27,"fly",1.35,3.6]],
    [["CH5-Faune06-01-Fourmilion-Ambre-Anime.glb","Fourmilion ambre",.22,"ground",.44,2.4],["CH5-Faune06-02-Tenebrion-de-Basalte-Anime.glb","Ténébrion de basalte",.24,"ground",.54,2.4],["CH5-Faune06-03-Fennec-Solaire-Anime.glb","Fennec solaire",.71,"ground",1.85,5.1],["CH5-Faune06-04-Gerboise-Cuivree-Anime.glb","Gerboise cuivrée",.43,"ground",1.45,3.8],["CH5-Faune06-05-Tarentule-des-Sables-Anime.glb","Tarentule des sables",.26,"ground",.66,2.6],["CH5-Ambiance-Cactus-Nomade-Anime.glb","Cactus nomade",.88,"ground",.62,3.0],["CH5-Ambiance-Sauterelle-des-Dunes-Anime.glb","Sauterelle des dunes",.28,"ground",.87,2.8],["CH5-Ambiance-Fennec-des-Gemmes-Anime.glb","Fennec des gemmes",.68,"ground",1.7,4.6],["CH5-Ambiance-Gerboise-Saphir-Anime.glb","Gerboise saphir",.39,"ground",1.4,3.6]],
    [["CH1-Faune06-03-Luciole-Emeraude-Anime.glb","Luciole",.17,"fly",1.1,3.4],["CH4-Faune06-05-Papillon-Prismatique-Anime.glb","Papillon",.22,"fly",1.2,3.4],["CH4-Faune06-02-Coccinelle-Email-Anime.glb","Coccinelle",.14,"ground",.42,2.1],["CH1-Faune06-04-Lapin-des-Trefles-Anime.glb","Lapin",.65,"ground",1.6,4.0]]
]
# Six or more independent activity areas per chapter, entirely outside the bosses.
const ZONES := [
    [217.0,155.0,96.0,34.0,-29.0,-97.0,-165.0],
    [284.0,196.0,132.0,43.0,-38.0,-129.0,-229.0],
    [260.0,215.0,165.0,105.0,53.0,-10.0,-75.0,-147.0],
    [217.0,194.0,148.0,108.0,57.0,15.0,-47.0,-109.0],
    [129.0,104.0,71.0,38.0,5.0,-37.0,-79.0],
    [129.0,105.0,65.0,20.0,-28.0,-78.0]
]
const PLANTS := [["fern","flowers"],["reeds","lily"],["thorn","mushroom"],["garden","hedge"],["cactus","dry"],["garden","flowers"]]


# 20 original, rigged, modular human models from Sync 30's asset library.
const MODULAR_ROOT := "res://assets/ambiance/modular/"
const MODULAR := [
    ["01-AMARA.glb","05-NORA.glb","08-KOFFI.glb"],
    ["04-IDRIS.glb","07-YUNA.glb","12-FADI.glb"],
    ["02-LIO.glb","09-ELENA.glb","14-INES.glb"],
    ["03-SORA.glb","06-MATEO.glb","11-TESSA.glb"],
    ["10-RAFIQ.glb","13-BAKARY.glb","18-AISHA.glb"],
    ["15-LEON.glb","17-NATHAN.glb","20-LUCIA.glb"],
    ["16-MAYA.glb","19-KENJI.glb"]
]
