# 강물 등불 에셋 제작 프롬프트

내장 이미지 생성 도구에서 세 시안을 참고해 원화 14장을 제작했다. `01-moonlight.png`, `02-hanji.png`, `03-festival.png`는 기존 시안 폴더 `river-lantern-art`의 파일이다. 원화의 투명 여백을 기준으로 오브젝트를 분리했다. UI와 빛 효과 두 개는 Flutter로 따로 렌더링했다.

## 종이배와 등불, 장애물 · 달빛

참조 파일 `01-moonlight.png` · `transparent_background=true`

```text
Use case: background-extraction. INPUT IMAGE = exact character, collectible and obstacle design reference from my 2D mobile game. Deliver a production sprite atlas PNG of FOUR isolated objects with genuine alpha transparency. Treat it as extracting the objects from this exact screenshot at high resolution; preserve the same object designs, colors, direction and proportions, reconstructing crisp full detail. SQUARE canvas, four equal quadrants arranged in an invisible 2x2 grid, one object per quadrant, with broad completely clear gutters across the exact horizontal and vertical centerlines. Each object must lie within the middle 82% of its own quadrant, centered horizontally AND vertically. Retain original game's front-facing flattened 2D angle. No art is cut off.
TOP LEFT at (25%,25%): the original ivory origami paper sailboat from lower center of the reference, side-on silhouette horizontal hull, ONE large simple folded triangular central sail, fold down the middle, tiny glowing white wax candle on left rim of hull with a small golden flame. No mast, no second sail, no change in perspective. About 38% of canvas width.
TOP RIGHT at (75%,25%): a single upright orange-gold luminous Korean ribbed paper lantern like the game's pickup. Red top & bottom caps, no handle, no tassels. Looks bright from within, no exterior bloom. About 30% of canvas height.
BOTTOM LEFT (25%,75%): one cool blue faceted, slightly rounded squat boulder. Just the rock visible above the water, no foam, no waves, no water. About 34% of canvas width.
BOTTOM RIGHT (75%,75%): one long perfectly horizontal log with textured bark, cut end with growth rings facing viewer on the RIGHT as in the reference. Log aspect ratio about 5.5:1, width about 41% of canvas. No branch.
STRICT TRANSPARENCY: just these four self-contained sprites, no water at all, NO reflections, NO ripples, NO glow beyond the silhouette except the candle, no grounding shadows, no background scene, no backdrop, no grid lines, no text, no UI, no borders, no labels. All canvas pixels outside the objects are transparent. No checkerboard drawn. Copy the hand-painted, slightly grainy indigo moonlit Korean watercolor and gouache art, warm softly illuminated cream paper, cool gray-blue painterly blue slate stone and the richly textured natural honey-brown bark. Delicate brushstrokes.
```

## 종이배와 등불, 장애물 · 한지

참조 파일 `02-hanji.png` · `transparent_background=true`

```text
Use case: background-extraction. INPUT IMAGE = exact character, collectible and obstacle design reference from my 2D mobile game. Deliver a production sprite atlas PNG of FOUR isolated objects with genuine alpha transparency. Treat it as extracting the objects from this exact screenshot at high resolution; preserve the same object designs, colors, direction and proportions, reconstructing crisp full detail. SQUARE canvas, four equal quadrants arranged in an invisible 2x2 grid, one object per quadrant, with broad completely clear gutters across the exact horizontal and vertical centerlines. Each object must lie within the middle 82% of its own quadrant, centered horizontally AND vertically. Retain original game's front-facing flattened 2D angle. No art is cut off.
TOP LEFT at (25%,25%): the original ivory origami paper sailboat from lower center of the reference, side-on silhouette horizontal hull, ONE large simple folded triangular central sail, fold down the middle, tiny glowing white wax candle on left rim of hull with a small golden flame. No mast, no second sail, no change in perspective. About 38% of canvas width.
TOP RIGHT at (75%,25%): a single upright orange-gold luminous Korean ribbed paper lantern like the game's pickup. Red top & bottom caps, no handle, no tassels. Looks bright from within, no exterior bloom. About 30% of canvas height.
BOTTOM LEFT (25%,75%): one cool blue faceted, slightly rounded squat boulder. Just the rock visible above the water, no foam, no waves, no water. About 34% of canvas width.
BOTTOM RIGHT (75%,75%): one long perfectly horizontal log with textured bark, cut end with growth rings facing viewer on the RIGHT as in the reference. Log aspect ratio about 5.5:1, width about 41% of canvas. No branch.
STRICT TRANSPARENCY: just these four self-contained sprites, no water at all, NO reflections, NO ripples, NO glow beyond the silhouette except the candle, no grounding shadows, no background scene, no backdrop, no grid lines, no text, no UI, no borders, no labels. All canvas pixels outside the objects are transparent. No checkerboard drawn. Copy the richly tactile Korean hanji diorama art: crisp folded ivory paper fibrous sail and hull, sharp sculpted, faceted slate-blue origami boulder, pleated paper orange lantern and layered brown torn paper bark. Physical construction-paper details.
```

## 종이배와 등불, 장애물 · 축제

참조 파일 `03-festival.png` · `transparent_background=true`

```text
Use case: background-extraction. INPUT IMAGE = exact character, collectible and obstacle design reference from my 2D mobile game. Deliver a production sprite atlas PNG of FOUR isolated objects with genuine alpha transparency. Treat it as extracting the objects from this exact screenshot at high resolution; preserve the same object designs, colors, direction and proportions, reconstructing crisp full detail. SQUARE canvas, four equal quadrants arranged in an invisible 2x2 grid, one object per quadrant, with broad completely clear gutters across the exact horizontal and vertical centerlines. Each object must lie within the middle 82% of its own quadrant, centered horizontally AND vertically. Retain original game's front-facing flattened 2D angle. No art is cut off.
TOP LEFT at (25%,25%): the original ivory origami paper sailboat from lower center of the reference, side-on silhouette horizontal hull, ONE large simple folded triangular central sail, fold down the middle, tiny glowing white wax candle on left rim of hull with a small golden flame. No mast, no second sail, no change in perspective. About 38% of canvas width.
TOP RIGHT at (75%,25%): a single upright orange-gold luminous Korean ribbed paper lantern like the game's pickup. Red top & bottom caps, no handle, no tassels. Looks bright from within, no exterior bloom. About 30% of canvas height.
BOTTOM LEFT (25%,75%): one cool blue faceted, slightly rounded squat boulder. Just the rock visible above the water, no foam, no waves, no water. About 34% of canvas width.
BOTTOM RIGHT (75%,75%): one long perfectly horizontal log with textured bark, cut end with growth rings facing viewer on the RIGHT as in the reference. Log aspect ratio about 5.5:1, width about 41% of canvas. No branch.
STRICT TRANSPARENCY: just these four self-contained sprites, no water at all, NO reflections, NO ripples, NO glow beyond the silhouette except the candle, no grounding shadows, no background scene, no backdrop, no grid lines, no text, no UI, no borders, no labels. All canvas pixels outside the objects are transparent. No checkerboard drawn. Copy this rich, clean Korean ink festival illustration style: midnight-violet rock with crisp blue lit facets, glowing vermilion-gold lantern, luminous ivory white paper boat with warm rim lighting, red chestnut log with honey orange edges. Fine ink and elegant cel-shading.
```

## 수면 · 달빛

참조 파일 `01-moonlight.png` · `transparent_background=false`

```text
Use case: background-replacement. From the supplied mobile game concept painting, export a production background plate for the RIVER WATER ONLY. This is art for the bottommost layer, a portrait image covering a tall phone 9:18. Repaint and reconstruct the empty water surface underneath every object all the way to all four image edges. Only the subdued texture and small variations in hue of the original dark night river water. Orthographic top down on the water, no horizon, NO subject of any kind. EXTREMELY dark, understated, low-contrast across the entire picture, deliberately designed as negative space. The water texture must fill the whole image edge to edge. No hard changes between top and bottom. No backlit patches. REMOVE ABSOLUTELY ALL: no boat, no boulders, no log, no lanterns, no lights, no moon disk, no banks, no scenery at the edges, no leaves, no foliage, no border or shadow frame, no user interface, no icons, no writing. Deliver one opaque water surface. Preserve the original deep Prussian-blue and navy watercolor grain textured night water surface, small occasional irregular horizontal strokes of ultramarine and muted silver blue, darkest rich indigo at edges like real pigment on cold-press paper. Delicate tiny ripple strokes that flow horizontally and fade. Keep central river lane quiet; the larger moon reflection will be placed separately.
```

## 수면 · 한지

참조 파일 `02-hanji.png` · `transparent_background=false`

```text
Use case: background-replacement. From the supplied mobile game concept painting, export a production background plate for the RIVER WATER ONLY. This is art for the bottommost layer, a portrait image covering a tall phone 9:18. Repaint and reconstruct the empty water surface underneath every object all the way to all four image edges. Only the subdued texture and small variations in hue of the original dark night river water. Orthographic top down on the water, no horizon, NO subject of any kind. EXTREMELY dark, understated, low-contrast across the entire picture, deliberately designed as negative space. The water texture must fill the whole image edge to edge. No hard changes between top and bottom. No backlit patches. REMOVE ABSOLUTELY ALL: no boat, no boulders, no log, no lanterns, no lights, no moon disk, no banks, no scenery at the edges, no leaves, no foliage, no border or shadow frame, no user interface, no icons, no writing. Deliver one opaque water surface. Preserve original dark peacock teal oceanic green Korean hanji paper fiber surface with very few delicate long horizontal thin cutpaper swishes like subtle ripples, fine strokes of muted teal. Keep understated, faint short layered paper-wave curves, like the water in the middle of the input. Not too decorative. Quiet low contrast, very dark textured teal.
```

## 수면 · 축제

참조 파일 `03-festival.png` · `transparent_background=false`

```text
Use case: background-replacement. From the supplied mobile game concept painting, export a production background plate for the RIVER WATER ONLY. This is art for the bottommost layer, a portrait image covering a tall phone 9:18. Repaint and reconstruct the empty water surface underneath every object all the way to all four image edges. Only the subdued texture and small variations in hue of the original dark night river water. Orthographic top down on the water, no horizon, NO subject of any kind. EXTREMELY dark, understated, low-contrast across the entire picture, deliberately designed as negative space. The water texture must fill the whole image edge to edge. No hard changes between top and bottom. No backlit patches. REMOVE ABSOLUTELY ALL: no boat, no boulders, no log, no lanterns, no lights, no moon disk, no banks, no scenery at the edges, no leaves, no foliage, no border or shadow frame, no user interface, no icons, no writing. Deliver one opaque water surface. Preserve the dark ink violet ultramarine and deep midnight-purple blue tones in the input. A few subtle flat horizontal tapered, gracefully sweeping S-shaped ripples as in the original illustrated water, fine strokes in muted cobalt purple, very subtle. Do not add moons, stars or glitter. Rich dark flat color like silk-screen poster print.
```

## 강둑 · 달빛

참조 파일 `01-moonlight.png` · `transparent_background=true`

```text
Use case: background-extraction. Input: reference painting of my mobile game. Output is a single portrait, 1:2 transparent RGBA PNG game parallax layer. Reconstruct only the two thin vertical ornamental bands at the LEFT and RIGHT shores. This is a separate foreground frame sprite. Transparent blank negative space MUST extend from the top to the bottom in the middle 58% of the canvas. NO top crosspiece, NO bottom crosspiece. Anchor ornamental artwork directly on the extreme left and extreme right edges, cropped flush at the outer sides, with details extending inward a little and alpha around delicate tips. Match the exact side-on placement as in this reference image, so left and right can be separated into two strips. Atmospheric, lovely fine details, graceful asymmetric spacing, night lighting. NOTHING ELSE. In particular absolutely NO background river surface, no backdrop, no floating objects, no boat, no rocks in the middle, no collectibles, no logs, no wakes, no text, no icons or HUD. Use actual transparent background, no checkerboard, no white cut line. Copy delicate watercolor and gouache shading on navy paper. The VERY NARROW left bank wears a long hanging spray of pointed weeping willow leaves at the very top left, tufts of long lithe reed blades and a few silvery reed plumes in clusters along the edge underneath. Right side wears sparse long lithe fluttering reeds, culminating in the bottom right near a single tiny pink lotus flower and pad. Rich dark green-blue low-key shadows with muted olive moonlit touches. Leave breathing gaps between tufts. Restrained as in original. No sky or ground, reeds and willow frame only.
```

## 강둑 · 한지

참조 파일 `02-hanji.png` · `transparent_background=true`

```text
Use case: background-extraction. Input: reference painting of my mobile game. Output is a single portrait, 1:2 transparent RGBA PNG game parallax layer. Reconstruct only the two thin vertical ornamental bands at the LEFT and RIGHT shores. This is a separate foreground frame sprite. Transparent blank negative space MUST extend from the top to the bottom in the middle 58% of the canvas. NO top crosspiece, NO bottom crosspiece. Anchor ornamental artwork directly on the extreme left and extreme right edges, cropped flush at the outer sides, with details extending inward a little and alpha around delicate tips. Match the exact side-on placement as in this reference image, so left and right can be separated into two strips. Atmospheric, lovely fine details, graceful asymmetric spacing, night lighting. NOTHING ELSE. In particular absolutely NO background river surface, no backdrop, no floating objects, no boat, no rocks in the middle, no collectibles, no logs, no wakes, no text, no icons or HUD. Use actual transparent background, no checkerboard, no white cut line. Replicate the physical Korean hanji papercut decoration. Two mostly continuous ultra-narrow vertical organic scalloping bands built up of flowing torn paper edges in muted teal and jade that undulate along EXTREME edges from top to bottom, subtle tiny gold thread line embedded in layered rim. Tuck a very few relatively small folded origami peach and pink lotus blooms and rounded lily pads in the layers, exactly like input. Very tactile real cut paper, elegant. Very thin. No water in the center; actual transparent alpha there.
```

## 강둑 · 축제

참조 파일 `03-festival.png` · `transparent_background=true`

```text
Use case: background-extraction. Input: reference painting of my mobile game. Output is a single portrait, 1:2 transparent RGBA PNG game parallax layer. Reconstruct only the two thin vertical ornamental bands at the LEFT and RIGHT shores. This is a separate foreground frame sprite. Transparent blank negative space MUST extend from the top to the bottom in the middle 58% of the canvas. NO top crosspiece, NO bottom crosspiece. Anchor ornamental artwork directly on the extreme left and extreme right edges, cropped flush at the outer sides, with details extending inward a little and alpha around delicate tips. Match the exact side-on placement as in this reference image, so left and right can be separated into two strips. Atmospheric, lovely fine details, graceful asymmetric spacing, night lighting. NOTHING ELSE. In particular absolutely NO background river surface, no backdrop, no floating objects, no boat, no rocks in the middle, no collectibles, no logs, no wakes, no text, no icons or HUD. Use actual transparent background, no checkerboard, no white cut line. The richly illustrated banks of the Korean autumn festival at night exactly like the source. Very narrow alternating sections of the traditional curved dark tiled roof eaves and softly illuminated amber lattice windows of Korean hanoks cropped by the side edges, separate clusters of deep red maple, dark rocks, golden reeds and tiny shore lamps. Top left a few persimmons. Small traditional motifs and quiet gaps between clusters. Exquisite restrained cel shaded ink art with midnight-violet shadows, cut cleanly around the shoreline. Omit the red bridge entirely, that is a different layer. No elements out in open water.
```

## 장식 · 달빛

참조 파일 `01-moonlight.png` · `transparent_background=true`

```text
Use case: illustration-story. INPUT is MY game used solely as visual reference for design, color, and lighting. Make a TRANSPARENT 2x2 SPRITE SHEET, only 4 INDIVIDUAL GAME OBJECTS in four equal quadrants on a SQUARE canvas. Reproduce as asset cutouts the riverbank environment decorations that border this game screen. Every sprite freestanding, entirely contained inside its quadrant, nothing cut off. Real transparent background with large empty gutters between elements centered at 50% of each axis, no dividers or boxes, no water, no solid or checkered background, NO HUD, no letters, no boat, no text, no UI, no scenery outside individual elements. All objects <42% canvas width and <42% canvas height. Original misty indigo moonlight watercolor illustration with elegant fine drybrush pigment. TOP LEFT: isolated graceful weeping willow bough leaning down from the left with a spray of long tapering olive leaves. TOP RIGHT: one upright bunch of cool, delicate green riverside reeds with silvery pampas feather flower heads. BOTTOM LEFT: isolated tiny blush pink lotus in bloom floating on small rounded blue-green leaves with one slender closed bud on a stem. BOTTOM RIGHT: just a golden silver moonlight reflection on water, a soft interrupted patch of pale creamy gold made of separate irregular horizontal shimmering brush marks and transparent gaps between them. NO water underneath it, NO actual moon sphere, just the play of horizontal paint strokes. This is a decal for a deep navy dark background.
```

## 장식 · 한지

참조 파일 `02-hanji.png` · `transparent_background=true`

```text
Use case: illustration-story. INPUT is MY game used solely as visual reference for design, color, and lighting. Make a TRANSPARENT 2x2 SPRITE SHEET, only 4 INDIVIDUAL GAME OBJECTS in four equal quadrants on a SQUARE canvas. Reproduce as asset cutouts the riverbank environment decorations that border this game screen. Every sprite freestanding, entirely contained inside its quadrant, nothing cut off. Real transparent background with large empty gutters between elements centered at 50% of each axis, no dividers or boxes, no water, no solid or checkered background, NO HUD, no letters, no boat, no text, no UI, no scenery outside individual elements. All objects <42% canvas width and <42% canvas height. Authentic handmade paper collage illustration as in input, tiny cast shadows on folds, paper grain, every cut edge crisp and separate. TOP LEFT: one open coral-orange colored origami lotus flower, no leaves. TOP RIGHT: an open peach-pink origami lotus blossom at three quarter angle, no leaves. BOTTOM LEFT: one compact cluster of three lily pads cut out of olive green and jade-colored dyed Korean mulberry paper, golden fine veins, viewed from above. BOTTOM RIGHT: a ripple made of two very thin tapering peacock-teal curves and ONE long fine metallic gold thread curling elegantly like a single tiny streamlined water current, no pool underneath. Keep these four elements distinct and well-separated.
```

## 장식 · 축제

참조 파일 `03-festival.png` · `transparent_background=true`

```text
Use case: illustration-story. INPUT is MY game used solely as visual reference for design, color, and lighting. Make a TRANSPARENT 2x2 SPRITE SHEET, only 4 INDIVIDUAL GAME OBJECTS in four equal quadrants on a SQUARE canvas. Reproduce as asset cutouts the riverbank environment decorations that border this game screen. Every sprite freestanding, entirely contained inside its quadrant, nothing cut off. Real transparent background with large empty gutters between elements centered at 50% of each axis, no dividers or boxes, no water, no solid or checkered background, NO HUD, no letters, no boat, no text, no UI, no scenery outside individual elements. All objects <42% canvas width and <42% canvas height. Ink-like, crisp and delicate cel shaded Korean folk-tale artwork as in input, superb warm golden light / cool midnight-violet shadow contrast. TOP LEFT: a dark branch with maple leaves in vermilion, tangerine and russet Autumn colors. TOP RIGHT: the branch with three whole Korean orange persimmons, dark olive leaves. BOTTOM LEFT: one small and very refined traditional Korean hanok riverside house seen from just overhead with midnight dark curved tiled eaves, a pair of amber lit wooden lattice windows and a few dark stepping stones at the base. BOTTOM RIGHT: single charming standing black traditional wooden square bank lantern with a tiny peaked roof and glowing amber yellow window panes on a natural dark slate stone. No background landscape.
```

## 공통 물 효과

참조 파일 `01-moonlight.png` · `transparent_background=true`

```text
Use case: background-extraction. Input mobile gameplay screenshot used as reference for small water reflectance decals only. Generate a transparent PNG of FOUR game VFX overlays ATLAS, 2 x 2 equal quadrants in a square image. Four SEPARATE decals with very generous transparent spacing in the center between quadrants. Do not include the underlying solid objects that cause the ripples. Only paint these delicate bright fine strokes, floating on actual alpha transparency. Each mark must have clear alpha all the way around it. 
TOP LEFT: boat wake only. Two delicate rippled, layered, swishing ivory and pale ice-blue strokes forming a shallow V shape, pointing DOWN, no boat. 
TOP RIGHT: lantern reflection only. Five honey-gold horizontal brushmarks, irregularly broken each thinner and shorter downward, stacked to suggest lantern light reflecting in gentle ripples. No lantern. No visible source, no water background.
BOTTOM LEFT: two silvery ice-blue, slim parallel curved arcs ∩ above each other forming the crest of a thin splash of foam appearing against a boulder, a few tiny spray droplets. NO rock.
BOTTOM RIGHT: thin detached pale blue irregular concentric oval water ripples as seen from an angle, a flat horizontal ellipse, open transparent center. 
The four decals are designed to be placed on very dark navy water later. NO water or shadow fill, NO blue pool, no liquid mass, no background at all, no boat, no rocks, no UI, no letters, no gridded lines. Real alpha.
```

## 축제 다리

참조 파일 `03-festival.png` · `transparent_background=true`

```text
Use case: background-extraction. Extract and restore only the little arched red footbridge seen behind the lives counter at the very top of this mobile game art. Reconstruct the entire wooden span cleanly including the cropped parts. Deliver one fully isolated dark red Korean wooden bridge from directly in front, a very wide and shallow side elevation with a gentle arch like the reference; 8 units across by 1 unit high, horizontal, centered, entirety visible. Midnight purple cross-beam with an open curved underside, vermilion lacquer rails, slender rail posts, and exactly TWO small golden-lit square lanterns on slightly taller posts at one-third and two-thirds. A few very fine warm highlights on lacquer edges, subtle cel shaded silk screen illustration in the precise midnight blue red and warm golden palette of the art. Extra wide landscape format transparent PNG. Make full use of width with just 5 percent empty space on each side. True transparent background above, through the railings, below the arch and around everything. NO water or reflections, no riverbank, no pillars below deck, no icons, no HUD, no writing, no sky, no text, no background, no square frame, no backdrop, no checkerboard. Only the bridge.
```
