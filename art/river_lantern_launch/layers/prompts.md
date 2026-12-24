# 시작 화면 레이어 제작 프롬프트

내장 이미지 생성 도구로 6개 원화를 제작했다. 참조한 파일은 이전 시작 화면 시안의 `river-background.png`와 `icon.png`다. Flutter에서는 배 앞면과 안쪽, 반사광 다섯 줄을 각각 내보내고 원작의 방사형 빛 표현으로 반딧불과 등불 주변광을 렌더링했다.

## river_clean

참조 파일 `river-background.png` · `transparent_background=false`

```text
Use case: precise inpainting. We need the background plate for animating this exact game splash picture. Edit the input image with only the following REMOVALS. Erase the entire little lantern, paper boat, the halo that surrounds them, all small luminous firefly dots (including the one far right) and all the elliptical ripple rings around the boat, and the bright golden marks directly underneath. ALSO REMOVE the high, silver white column of reflected moonlight between the green willow branches. Fill all these holes seamlessly with exactly matching uninterrupted dark indigo blue water texture sampled from the adjacent areas, a delicate dark blue watercolor wash with very slight natural cool horizontal water texture. The inner river should be empty and calm from the very top to the very bottom, all deep navy, no light source. Keep the whole rest of this exact image pixel-faithful, same blue values. Unchanged dimensions, tall 928 x 1695 aspect. Preserve every edge, all willow foliage in both top corners, the reed tufts on the left bottom and the pink lotus, bud and lily pads bottom right EXACTLY in place, identical size, color and detail. Unchanged framing, no zoom, no changes to style. No other changes. No horizon, no white moon, no bright lights, no sparkles, no boat, no background objects, no text at all. Portrait full-bleed opaque PNG.
```

## boat

참조 파일 `icon.png`, `river-background.png` · `transparent_background=true`

```text
Use case: background-extraction. Image 1 is the exact detailed hero icon, image 2 is its smaller version from the game. Isolate JUST the ivory folded origami BOAT with the lantern removed, as one empty transparent PNG cutout. Preserve the exact reference silhouette of this LOW, LONG, horizontal, perfectly symmetric shallow hull with a very low center fold. No mast, NO sail, NO lantern. As if you erased the lantern, water and background, reconstructed the small area where the lantern had been, retaining all creases, palette and shading the same. The long shallow horizontal trapezoid boat is about 3.55 times wider than tall. The tips point left and right exactly level. Lower front facets ivory and cream shading to cool violet blue along its flat base, fine watercolor paper. Preserve golden reflected light on the interior faces, rim and luminous paper folds. Carefully match the key geometry: back edge runs almost horizontally from tip to tip, warm honey GOLD INNER SURFACE visible. The front folded rim is a shallow V descending to center-left, rising back up to a very small central peak, descending down to center-right then rising back up to right tip. Central upward folded peak slightly LOWER than tips as in reference. The subtle vertical crease continues to center bottom edge. This is an EMPTY tiny open boat with nothing behind it, no triangles sticking up or protruding from it. NO water, no ripples, no reflection under the boat, no cast shadow, no outer glow. Exactly one level cutout, minimal safe clear margin. Wide landscape canvas, 3:1. Render the composition close up so the boat occupies most of width without clipping. Genuine alpha transparency all around the isolated sprite. No surrounding art, no borders, lettering, checkerboard or backdrop.
```

## lantern

참조 파일 `icon.png`, `river-background.png` · `transparent_background=true`

```text
Use case: background-extraction. Isolate exactly the single golden-orange Korean hanji LANTERN from input image 1, for an animated sprite in the same game (image 2). Remove the entire boat and draw in the small missing portion of the round lantern body that was behind the boat. Make one beautiful full independent upright lamp on true transparent alpha. It MUST be the exact same lantern in color, paper grain, outline, lighting and proportions. Vermilion RED short round open top collar with a shallow elliptical opening exactly as in the original. Round plump slightly tall tangerine apricot glowing paper globe with six or seven slim darker orange curved vertical ribs, bright buttery yellow soft center, very fine luminous handmade paper grain. Same symmetrical frontal view, no tilt. Maintain the clear red top. The bottom of the lantern curves naturally round down to a simple tucked-in small neat bottom end, hidden in game. No handle, no string, no hanging elements, no tassel, no floating marks, no text. No exterior glow or bloom whatsoever, another layer handles that. No boat of any kind, no white paper, no folds or rim of boat, no water, no reflections, no ground or cast shadow, no black. Leave a clean 6% transparent margin all around. Portrait close-up cutout sprite, actual clear alpha all around, no matte, no drawn checkerboard.
```

## gold_reflection

참조 파일 `river-background.png`, `icon.png` · `transparent_background=true`

```text
Use case: background-extraction. Input 1 is the exact finished splash illustration for my mobile game. Input 2 is a close up of the subject. Output just the small stack of delicate irregular GOLDEN LIGHT REFLECTION STREAKS floating on the water directly beneath the boat in image 1, meticulously isolated on actual alpha transparency. Remove every other element. WIDE LANDSCAPE 2.4:1 canvas. Enlarge and paint over the extracted highlights maintaining their unique hand-painted texture. Four to five broken, nearly flat warm horizontal irregular dry-brush GOLDEN lines of reflected light, aligned vertically under each other with slightly irregular gaps, decreasing width as they go down. Like a very shallow triangle of light pointing downwards. Uppermost brush stroke about 90% of canvas width sweeping out to very fine tips, brightest soft buttercream gold at center with amber orange glittering edges. Second about 65% width, third 40%, fourth 23%, very last one a short dash. Hand painted Korean watercolor with subtle, finely textured gouache glints. Detached slim irregular fluid shapes. Plenty of pure clear transparent area between strokes. Keep all tips and ends on canvas, gentle 5% padding around. JUST these glints, NO water base, no blues, no black matte, NO other object, NO BOAT, NO LANTERN, no moon, no white moonlight, no fiery dots, no sky, NO lines around the boat or ring, no backdrop, no checkerboard, NO text. This is the transparent light accent sprite to composite over dark blue later.
```

## moon_reflection

참조 파일 `river-background.png` · `transparent_background=true`

```text
Use case: background-extraction. Isolate the COLUMN OF SILVERY REFLECTED MOONLIGHT visible at the TOP CENTER of this painting, between the willows. It will be a transparent shimmery static decal sprite for our original game to layer over dark navy blue. Copy this specific motif only, enlarged to fill a nearly square image. Faithfully preserve the loose irregular tapering column of pale silver, blue-white, pearl-cream, broken horizontal brushstrokes, each one a little uneven, aligned one above the next, cluster of larger broader glints at mid-height, a few fine separated short flecks on the upper and lower ends. A beautifully hand-painted Korean gouache and watercolor texture, shimmering luminous irregular brush edges. Generous fully transparent gaps between highlights. Only LIGHT pixels floating in true alpha transparency like the original. Leave comfortable 6% clear margins around the full reflection. STRICTLY NO water backdrop, no dark pixels, no outlines, NO blue pond, NO sky, NO circular moon, no sun, no plants or willow leaves, no boat, NO gold reflections, no stars, no text, no other subjects, no checkered backdrop. This is a single isolated light shimmer decal with actual translucent alpha edges.
```

## ripple

참조 파일 `river-background.png`, `icon.png` · `transparent_background=true`

```text
Use case: background-extraction. Extract just the very FLAT ELLIPTICAL WATER RIPPLE LINES that appear where the little boat is touching the water at its base in the first reference. Second reference shows a close up of the thin ellipse. Deliver a transparent game sprite with no boat. Two concentric, slightly irregular very long, very thin, low horizontal water ellipse outlines one inside another, like the two gently rippling rings left on the surface after a drop of water. Width as wide as possible with 6% safe margins, height about ONE NINTH of their width, very foreshortened like in the game. Subtle tapered broken arcs, not equal weight or uniform, with a few fine flecks of foam. Delicate blue-grey watercolor and fine dry brush gouache texture, luminous desaturated medium cerulean and cool silvery blue highlights designed for a deep navy river. Isolated thin strokes of blue on true transparency. Large transparent empty opening, nothing in the middle. No pools of water, NO painted filled shapes, no splashes, no droplet, no shadows, NO warm colors, NO yellow or gold streaks or glints, NO reflection, NO BOAT, NO lantern, no plants, no background, NO dark ground, no checkerboard, no text. WIDE 3:1 landscape PNG. Precise cutout with real alpha transparency. Only these flat blue elliptical water concentric ripple rings.
```


