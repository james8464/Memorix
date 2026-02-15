App icons

A unique, memorable icon expresses your app’s or game’s purpose and personality and helps people recognise it at a glance.
A sketch of the App Store icon. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Your app icon is a crucial aspect of your app’s or game’s branding and user experience. It appears on the Home Screen and in key locations throughout the system, including search results, notifications, system settings, and share sheets. A well-designed app icon conveys your app’s or game’s identity clearly and consistently across all Apple platforms.
An image that shows variations of the Photos app's app icon as it appears on different platforms. All variations have the same overall design over different background shapes.
Layer design
Although you can provide a flattened image for your icon, layers give you the most control over how your icon design is represented. A layered app icon comes together to produce a sense of depth and vitality. On each platform, the system applies visual effects that respond to the environment and people’s interactions.
App icons include a background layer and one or more foreground layers that coalesce to create dimensionality. These icons take on Liquid Glass attributes like specular highlights, frostiness, and translucency, which respond to changes in lighting and device movement.

You use your favourite design tool to craft the individual foreground layers of your app icon. You then import your icon layers into Icon Composer, a design tool included with Xcode and available from the Apple Developer website. In Icon Composer, you define the background layer for your icon, adjust your foreground layer placement, apply visual effects like transparency, define default, dark, clear, and tinted appearance variants, and export your icon for use in Xcode. For additional guidance, see Creating your app icon using Icon Composer.
A screenshot of the Photos app icon in Icon Composer.
Icon Composer
Prefer clearly defined edges in foreground layers. To ensure system-drawn highlights and shadows look best, avoid soft and feathered edges on foreground layer shapes.
Vary opacity in foreground layers to increase the sense of depth and liveliness. For example, the Photos icon separates its centerpiece into multiple layers that contain translucent pieces, bringing greater dynamism to the design. Importing fully opaque layers and adjusting transparency in Icon Composer lets you preview and make adjustments to your design based on how transparency and system effects impact one another.
Design a background that both stands out and emphasizes foreground content. Subtle top-to-bottom, light-to-dark gradients tend to respond well to system lighting effects. Icon Composer supports solid colours and gradients for background layers, making it unnecessary to import custom background images in most cases. If you do import a background layer, make sure it’s full-bleed and opaque.
Prefer vector graphics when bringing layers into Icon Composer. Unlike raster images, vector graphics (such as SVG or PDF) scale gracefully and appear crisp at any size. Outline artwork and convert text to outline in your design. For mesh gradients and raster artwork, prefer PNG format because it’s a lossless image format.
Icon shape
An app icon's shape varies based on a platform's visual language. The system applies masking to produce the final icon shape.


Produce appropriately shaped, unmasked layers. The system masks all layer edges to produce an icon's final shape. Providing layers with pre-defined masking negatively impacts specular highlight effects and makes edges look jagged.
Keep primary content centred to avoid truncation when the system adjusts corners or applies masking. To help with icon placement, use the grids in the app icon production templates, which you can find in Apple Design Resources.
Design
Embrace simplicity in your icon design. Simple icons tend to be easiest for people to understand and recognise. An icon with fine visual features might look busy when rendered with system-provided shadows and highlights, and details may be hard to discern at smaller sizes. Find a concept or element that captures the essence of your app or game, make it the core idea of your icon, and express it in a simple, unique way with a minimal number of shapes. Prefer a simple background, such as a solid colour or gradient, that puts the emphasis on your primary design — you don’t need to fill the entire icon canvas with content.
An image of the Podcasts app icon.
The Podcasts app icon
An image of the Home app icon.
The Home app icon
Provide a visually consistent icon design across all the platforms your app supports. A consistent design helps people quickly find your app wherever it appears and prevents people from mistaking your app for multiple apps.
Consider basing your icon design around filled, overlapping shapes. Overlapping solid shapes in the foreground, particularly when paired with transparency and blurring, can give an icon a sense of depth.
An illustration of two circles centred above a grid. One circle encloses the other. The inner circle has a solid fill. The outer circle is larger than the inner circle, allowing some space between them. The outer circle has no fill and shows just an outline.
An X in a circle to indicate incorrect usage.
An illustration of two circles centred above a grid. One circle encloses the other. The inner circle has a solid fill. The outer circle is larger than the inner circle, has no outline, and has a semi-transparent fill that allows the background grid to show through. Together, the two circles give the impression that the inner circle is resting upon the outer circle.
A checkmark in a circle to indicate correct usage.
Include text only when it's essential to your experience or brand. Text in icons doesn't support accessibility or localisation, is often too small to read easily, and can make an icon appear cluttered. In some contexts, your app name already appears nearby, making it redundant to display the name within the icon itself. Although displaying a mnemonic like the first letter of your app's name can help people recognise your app or game, avoid including nonessential words that tell people what to do with it — like "Watch" or "Play" — or context-specific terms like "New."
Prefer illustrations to photos and avoid replicating UI components. Photos are full of details that don’t work well when displayed in different appearances, viewed at small sizes, or split into layers. Instead of using photos, create a graphic representation of the content that emphasizes the features you want people to notice. Similarly, if your app has an interface that people recognise, don’t just replicate standard UI components or use app screenshots in your icon.
Don’t use replicas of Apple hardware products. Apple products are copyrighted and can’t be reproduced in your app icons.
Visual effects
Let the system handle blurring and other visual effects. The system dynamically applies visual effects to your app icon layers, so there’s no need to include specular highlights, drop shadows between layers, beveled edges, blurs, glows, and other effects. In addition to interfering with system-provided effects, custom effects are static, whereas the system supplies dynamic ones. If you do include custom visual effects on your icon layers, use them intentionally and test carefully with Icon Composer, in Simulator, or on device to make sure they appear as expected and don’t conflict with system effects.
Create layer groupings to apply effects to multiple layers at once. System effects typically occur on individual layers. If it makes sense for your design, however, you can group several layers together in Icon Composer or your design tool so effects occur at the group level.
Appearances
People can choose whether their app icons are default, dark, clear, or tinted in appearance. For example, someone may want to personalize their app icon appearance to complement their wallpaper. You can design app icon variants for every appearance variant, and the system automatically generates variants you don't provide.
Keep your icon’s features consistent across appearances. To create a seamless experience, keep your icon’s core visual features the same in the default, dark, clear, and tinted appearances. Avoid creating custom icon variants that swap elements in and out with each variant, which may make it harder for people to find your app when they switch appearances.
Design dark and tinted icons that feel at home beside system app icons and widgets. You can preserve the colour palette of your default icon, but be mindful that dark icons are more subdued, and clear and tinted icons are even more so. A great app icon is visible, legible, and recognisable, regardless of its appearance variant.
Use your light app icon as the basis for your dark icon. Choose complementary colours that reflect the default design, and avoid excessively bright images. Colour backgrounds generally offer the greatest contrast in dark icons. For guidance, see Dark Mode.
Consider offering alternate app icons. It's possible to let people visit your app's settings to choose an alternate version of your app icon. For example, a sports app might offer icons for different teams, letting someone choose their favourite. If you offer this capability, make sure each icon you design remains closely related to your content and experience. Avoid creating one someone might mistake for another app.

Branding

Apps and games express their unique brand identity in ways that make them instantly recognisable while feeling at home on the platform and giving people a consistent experience.
A sketch of a megaphone, suggesting communication. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
In addition to expressing your brand in your app icon and throughout your experience, you have several opportunities to highlight it within the App Store. For guidance, see App Store Marketing Guidelines.
Best practices
Use your brand’s unique voice and tone in all the written communication you display. For example, your brand might convey feelings of encouragement and optimism by using plain words, occasional exclamation marks and emoji, and simple sentence structures.
Consider choosing an accent colour. On most platforms, you can specify a colour that the system applies to app elements like interface icons, buttons, and text. In macOS, people can also choose their own accent colour that the system can use in place of the colour an app specifies. For guidance, see Colour.
Consider using a custom font. If your brand is strongly associated with a specific font, be sure that it’s legible at all sizes and supports accessibility features like bold text and larger type. It can work well to use a custom font for headlines and subheadings while using a system font for body copy and captions, because the system fonts are designed for optimal legibility at small sizes. For guidance, see Typography.
Ensure branding always defers to content. Using screen space for an element that does nothing but display a brand asset can mean there’s less room for the content people care about. Aim to incorporate branding in refined, unobtrusive ways that don’t distract people from your experience.
Help people feel comfortable by using standard patterns consistently. Even a highly stylised interface can be approachable if it maintains familiar behaviours. For example, place UI components in expected locations and use standard symbols to represent common actions.
Resist the temptation to display your logo throughout your app or game unless it’s essential for providing context. People seldom need to be reminded which app they’re using, and it’s usually better to use the space to give people valuable information and controls.
Avoid using a launch screen as a branding opportunity. Some platforms use a launch screen to minimise the startup experience, while simultaneously giving the app or game a little time to load resources (for guidance, see Launch screens). A launch screen disappears too quickly to convey any information, but you might consider displaying a welcome or onboarding screen that incorporates your branding content at the beginning of your experience. For guidance, see Onboarding.
Follow Apple’s trademark guidelines. Apple trademarks must not appear in your app name or images. See Apple Trademark List and Guidelines for Using Apple Trademarks.


Colour


Judicious use of colour can enhance communication, evoke your brand, provide visual continuity, communicate status and feedback, and help people understand information.
A sketch of a paint palette, suggesting the use of colour. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
The system defines colours that look good on various backgrounds and appearance modes, and can automatically adapt to vibrancy and accessibility settings. Using system colours is a convenient way to make your experience feel at home on the device.
You may also want to use custom colours to enhance the visual experience of your app or game and express its unique personality. The following guidelines can help you use colour in ways that people appreciate, regardless of whether you use system-defined or custom colours.
Best practices
Avoid using the same colour to mean different things. Use colour consistently throughout your interface, especially when you use it to help communicate information like status or interactivity. For example, if you use your brand colour to indicate that a borderless button is interactive, using the same or similar colour to stylize noninteractive text is confusing.
Make sure all your app's colours work well in light, dark, and increased contrast contexts. Systems offer both light and dark appearance settings. System colours vary subtly depending on the system appearance, adjusting to ensure proper colour differentiation and contrast for text, symbols, and other elements. With the Increase Contrast setting turned on, the colour differences become far more apparent. When possible, use system colours, which already define variants for all these contexts. If you define a custom colour, make sure to supply light and dark variants, and an increased contrast option for each variant that provides a significantly higher amount of visual differentiation. Even if your app ships in a single appearance mode, provide both light and dark colours to support Liquid Glass adaptivity in these contexts.
Test your app's colour scheme under a variety of lighting conditions. Colours can look different when you view your app outside on a sunny day or in dim light. In bright surroundings, colours look darker and more muted. In dark environments, colours appear bright and saturated. Adjust app colours to provide an optimal viewing experience in the majority of use cases.
Test your app on different devices and displays. You can test the appearance of your app using different colour profiles — such as P3 and Standard RGB (sRGB). For guidance, see Colour management.
Consider how artwork and translucency affect nearby colours. Variations in artwork sometimes warrant changes to nearby colours to maintain visual continuity and prevent interface elements from becoming overpowering or underwhelming. Maps, for example, displays a light colour scheme when in map mode but switches to a dark colour scheme when in satellite mode. Colours can also appear different when placed behind or applied to a translucent element like a toolbar.
If your app lets people choose colours, prefer system-provided colour controls where available. Using built-in colour pickers provides a consistent user experience, in addition to letting people save a set of colours they can access from any app. For developer guidance, see ColorPicker.
Inclusive colour
Avoid relying solely on colour to differentiate between objects, indicate interactivity, or communicate essential information. When you use colour to convey information, be sure to provide the same information in alternative ways so people with colour blindness or other visual disabilities can understand it. For example, you can use text labels or glyph shapes to identify objects or states.
Avoid using colours that make it hard to perceive content in your app. For example, insufficient contrast can cause icons and text to blend with the background and make content hard to read, and people who are colour blind might not be able to distinguish some colour combinations. For guidance, see Accessibility.
Consider how the colours you use might be perceived in other countries and cultures. For example, red communicates danger in some cultures, but has positive connotations in other cultures. Make sure the colours in your app send the message you intend.
An illustration of an upward-trending stock chart in the Stocks app in English. The line of the graph is green to indicate the rising value of the stock during the selected time period.
Green indicates a positive trend in the Stocks app in English.
An illustration of an upward-trending stock chart in the Stocks app in Chinese. The line of the graph is red to indicate the rising value of the stock during the selected time period.
Red indicates a positive trend in the Stocks app in Chinese.
System colours
Avoid hard-coding system colour values in your app. Documented colour values are for your reference during the app design process. The actual colour values may fluctuate from release to release, based on a variety of environmental variables. Use APIs like Colour to apply system colours.
Systems also define sets of dynamic system colours that match the colour schemes of standard UI components and automatically adapt to both light and dark contexts. Each dynamic colour is semantically defined by its purpose, rather than its appearance or colour values. For example, some colours represent view backgrounds at different levels of hierarchy and other colours represent foreground content, such as labels, links, and separators.
Avoid redefining the semantic meanings of dynamic system colours. To ensure a consistent experience and ensure your interface looks great when the appearance of the platform changes, use dynamic system colours as intended. For example, don’t use the separator colour as a text colour, or secondary text label colour as a background colour.
Liquid Glass colour
By default, Liquid Glass has no inherent colour, and instead takes on colours from the content directly behind it. You can apply colour to some Liquid Glass elements, giving them the appearance of coloured or stained glass. This is useful for drawing emphasis to a specific control, like a primary call to action, and is the approach the system uses for prominent button styling. Symbols or text labels on Liquid Glass controls can also have colour.
Controls can use colour in the Liquid Glass background, like in a primary action button.
Symbols and text that appear on Liquid Glass can have colour, like in a selected tab bar item.
By default, Liquid Glass picks up the colour from the content layer behind it.
For smaller elements like toolbars and tab bars, the system can adapt Liquid Glass between a light and dark appearance in response to the underlying content. By default, symbols and text on these elements follow a monochromatic colour scheme, becoming darker when the underlying content is light, and lighter when it’s dark. Liquid Glass appears more opaque in larger elements like sidebars to preserve legibility over complex backgrounds and accommodate richer content on the material’s surface.
Apply colour sparingly to the Liquid Glass material, and to symbols or text on the material. If you apply colour, reserve it for elements that truly benefit from emphasis, such as status indicators or primary actions. To emphasise primary actions, apply colour to the background rather than to symbols or text. For example, the system applies the app accent colour to the background in prominent buttons — such as the Done button — to draw attention and elevate their visual prominence. Refrain from adding colour to the background of multiple controls.
An X in a circle to indicate incorrect usage.
A checkmark in a circle to indicate correct usage.
Avoid using similar colours in control labels if your app has a colorful background. While colour can make apps more visually appealing, playful, or reflective of your brand, too much colour can be overwhelming and make control labels more difficult to read. If your app features colorful backgrounds or visually rich content, prefer a monochromatic appearance for toolbars and tab bars, or choose an accent colour with sufficient visual differentiation. By contrast, in apps with primarily monochromatic content or backgrounds, choosing your brand colour as the app accent colour can be an effective way to tailor your app experience and reflect your company’s identity.
Be aware of the placement of colour in the content layer. Make sure your interface maintains sufficient contrast by avoiding overlap of similar colours in the content layer and controls when possible. Although colorful content might intermittently scroll underneath controls, make sure its default or resting state — like the top of a screen of scrollable content — maintains clear legibility.
Colour management
A colour space represents the colours in a colour model like RGB or CMYK. Common colour spaces — sometimes called gamuts — are sRGB and Display P3.
Diagram showing the colours included in the sRGB space, compared to the larger number of colours included in the P3 colour space.
A colour profile describes the colours in a colour space using, for example, mathematical formulas or tables of data that map colours to numerical representations. An image embeds its colour profile so that a device can interpret the image’s colours correctly and reproduce them on a display.
Apply colour profiles to your images. Colour profiles help ensure that your app’s colours appear as intended on different displays. The sRGB colour space produces accurate colours on most displays.
Use wide colour to enhance the visual experience on compatible displays. Wide colour displays support a P3 colour space, which can produce richer, more saturated colours than sRGB. As a result, photos and videos that use wide colour are more lifelike, and visual data and status indicators that use wide colour can be more meaningful. When appropriate, use the Display P3 colour profile at 16 bits per pixel (per channel) and export images in PNG format. Note that you need to use a wide colour display to design wide colour images and select P3 colours.
Provide colour space–specific image and colour variations if necessary. In general, P3 colours and images appear fine on sRGB displays. Occasionally, it may be hard to distinguish two very similar P3 colours when viewing them on an sRGB display. Gradients that use P3 colours can also sometimes appear clipped on sRGB displays. To avoid these issues and to ensure visual fidelity on both wide colour and sRGB displays, you can use the asset catalogue of your Xcode project to provide different versions of images and colours for each colour space.
Platform considerations
 — system and grouped — each of which contains primary, secondary, and tertiary variants that help you convey a hierarchy of information. In general, use the grouped background colours (systemGroupedBackground, secondarySystemGroupedBackground, and tertiarySystemGroupedBackground) when you have a grouped table view; otherwise, use the system set of background colours (systemBackground, secondarySystemBackground, and tertiarySystemBackground).
With both sets of background colours, you generally use the variants to indicate hierarchy in the following ways:
Primary for the overall view
Secondary for grouping content or elements within the overall view
Tertiary for grouping content or elements within secondary elements
Colour
Use for…
UIKit API
Label
A text label that contains primary content.
label
Secondary label
A text label that contains secondary content.
secondaryLabel
Tertiary label
A text label that contains tertiary content.
tertiaryLabel
Quaternary label
A text label that contains quaternary content.
quaternaryLabel
Placeholder text
Placeholder text in controls or text views.
placeholderText
Separator
A separator that allows some underlying content to be visible.
separator
Opaque separator
A separator that doesn’t allow any underlying content to be visible.
opaqueSeparator
Link
Text that functions as a link.
link
macOS
macOS defines the following dynamic system colours (you can also view them in the Developer palette of the standard Colour panel):
Colour
Use for…
AppKit API
Alternate selected control text colour
The text on a selected surface in a list or table.
alternateSelectedControlTextColor
Alternating content background colours
The backgrounds of alternating rows or columns in a list, table, or collection view.
alternatingContentBackgroundColors
Control accent
The accent colour people select in System Settings.
controlAccentColor
Control background colour
The background of a large interface element, such as a browser or table.
controlBackgroundColor
Control colour
The surface of a control.
controlColor
Control text colour
The text of a control that is available.
controlTextColor
Current control tint
The system-defined control tint.
currentControlTint
Unavailable control text colour
The text of a control that’s unavailable.
disabledControlTextColor
Find highlight colour
The colour of a find indicator.
findHighlightColor
Grid colour
The gridlines of an interface element, such as a table.
gridColor
Header text colour
The text of a header cell in a table.
headerTextColor
Highlight colour
The virtual light source onscreen.
highlightColor
Keyboard focus indicator colour
The ring that appears around the currently focused control when using the keyboard for interface navigation.
keyboardFocusIndicatorColor
Label colour
The text of a label containing primary content.
labelColor
Link colour
A link to other content.
linkColor
Placeholder text colour
A placeholder string in a control or text view.
placeholderTextColor
Quaternary label colour
The text of a label of lesser importance than a tertiary label, such as watermark text.
quaternaryLabelColor
Secondary label colour
The text of a label of lesser importance than a primary label, such as a label used to represent a subheading or additional information.
secondaryLabelColor
Selected content background colour
The background for selected content in a key window or view.
selectedContentBackgroundColor
Selected control colour
The surface of a selected control.
selectedControlColor
Selected control text colour
The text of a selected control.
selectedControlTextColor
Selected menu item text colour
The text of a selected menu.
selectedMenuItemTextColor
Selected text background colour
The background of selected text.
selectedTextBackgroundColor
Selected text colour
The colour for selected text.
selectedTextColor
Separator colour
A separator between different sections of content.
separatorColor
Shadow colour
The virtual shadow cast by a raised object onscreen.
shadowColor
Tertiary label colour
The text of a label of lesser importance than a secondary label.
tertiaryLabelColor
Text background colour
The background colour behind text.
textBackgroundColor
Text colour
The text in a document.
textColor
Under page background colour
The background behind a document’s content.
underPageBackgroundColor
Unemphasized selected content background colour
The selected content in a non-key window or view.
unemphasizedSelectedContentBackgroundColor
Unemphasized selected text background colour
A background for selected text in a non-key window or view.
unemphasizedSelectedTextBackgroundColor
Unemphasized selected text colour
Selected text in a non-key window or view.
unemphasizedSelectedTextColor
Window background colour
The background of a window.
windowBackgroundColor
Window frame text colour
The text in the window’s title bar area.
windowFrameTextColor
App accent colours
Beginning in macOS 11, you can specify an accent colour to customise the appearance of your app’s buttons, selection highlighting, and sidebar icons. The system applies your accent colour when the current value in General > Accent colour settings is multicolor.
A screenshot of the accent colour picker in the System Settings app.
If people set their accent colour setting to a value other than multicolor, the system applies their chosen colour to the relevant items throughout your app, replacing your accent colour. The exception is a sidebar icon that uses a fixed colour you specify. Because a fixed-colour sidebar icon uses a specific colour to provide meaning, the system doesn’t override its colour when people change the value of accent colour settings. For guidance, see Sidebars.


Dark Mode


Dark Mode is a systemwide appearance setting that uses a dark colour palette to provide a comfortable viewing experience tailored for low-light environments.
A sketch of concentric circles with half-filled areas, suggesting the presence of light and dark. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
People often choose Dark Mode as their default interface style, and they generally expect all apps and games to respect their preference. In Dark Mode, the system uses a dark colour palette for all screens, views, menus, and controls, and may also use greater perceptual contrast to make foreground content stand out against the darker backgrounds.
Best practices
Avoid offering an app-specific appearance setting. An app-specific appearance mode option creates more work for people because they have to adjust more than one setting to get the appearance they want. Worse, they may think your app is broken because it doesn’t respond to their systemwide appearance choice.
Ensure that your app looks good in both appearance modes. In addition to using one mode or the other, people can choose the Auto appearance setting, which switches between the light and dark appearances as conditions change throughout the day, potentially while your app is running.
Test your content to make sure that it remains comfortably legible in both appearance modes. For example, in Dark Mode with Increase Contrast and Reduce Transparency turned on (both separately and together), you may find places where dark text is less legible when it’s on a dark background. You might also find that turning on Increase Contrast in Dark Mode can result in reduced visual contrast between dark text and a dark background. Although people with strong vision might still be able to read lower contrast text, such text could be illegible for many. For guidance, see Accessibility.
In rare cases, consider using only a dark appearance in the interface. For example, it can make sense for an app that supports immersive media viewing to use a permanently dark appearance that lets the UI recede and helps people focus on the media.
The Stocks app uses a dark-only appearance
Dark Mode colours
The colour palette in Dark Mode includes dimmer background colours and brighter foreground colours. It’s important to realise that these colours aren’t necessarily inversions of their light counterparts: while many colours are inverted, some are not. For more information, see Specifications.
Embrace colours that adapt to the current appearance. Semantic colours automatically adapt to the current appearance. When you need a custom colour, add a Colour Set asset to your app's asset catalogue in Xcode, and specify the bright and dim variants of the colour. Avoid using hard-coded colour values or colours that don't adapt.
An illustration of a square with a light background and four colour swatches representing system colours in the light appearance.
System colours in the light appearance
An illustration of a square with a dark background and four colour swatches representing system colours in the dark appearance.
System colours in the dark appearance
Aim for sufficient colour contrast in all appearances. Using system-defined colours can help you achieve a good contrast ratio between your foreground and background content. At a minimum, make sure the contrast ratio between colours is no lower than 4.5:1. For custom foreground and background colours, strive for a contrast ratio of 7:1, especially in small text. This ratio ensures that your foreground content stands out from the background, and helps your content meet recommended accessibility guidelines.
Soften the colour of white backgrounds. If you display a content image that includes a white background, consider slightly darkening the image to prevent the background from glowing in the surrounding Dark Mode context.
Icons and images
The system uses SF Symbols (which automatically adapt to Dark Mode) and full-colour images that are optimised for both the light and dark appearances.
Use SF Symbols wherever possible. Symbols work well in both appearance modes when you use dynamic colours to tint them or when you add vibrancy. For guidance, see Colour.
Design separate interface icons for the light and dark appearances if necessary. For example, an icon that depicts a full moon might need a subtle dark outline to contrast well with a light background, but need no outline when it displays on a dark background. Similarly, an icon that represents a drop of oil might need a slight border to make the edge visible against a dark background.
An illustration of a black droplet icon against a light background.
Icon in the light appearance with no border
An illustration of a black droplet icon against a dark background. The icon has a white border to distinguish it from the similar surrounding colour.
Icon in the dark appearance with border for better contrast
Make sure full-colour images and icons look good in both appearances. Use the same asset if it looks good in both the light and dark appearances. If an asset looks good in only one mode, modify the asset or create separate light and dark assets. Use asset catalogs to combine your assets into a single named image.
An illustration of two people sitting at a restaurant table done in a simple, abstract style. The illustration has a light background and its details are clearly visible.
Illustration on a light background
An illustration of two people sitting at a restaurant table done in a simple, abstract style. The illustration has a dark background, and the darker portions of the image are hard to distinguish from the background.
On a dark background, the same illustration has poor contrast and many details are lost
An illustration of two people sitting at a restaurant table done in a simple, abstract style. The illustration has a dark background, and its colour values are adjusted to be clearly visible in contrast to the background.
Illustration adjusted for better contrast on a dark background
Text
The system uses vibrancy and increased contrast to maintain the legibility of text on darker backgrounds.
Use the system-provided label colours for labels. The primary, secondary, tertiary, and quaternary label colours adapt automatically to the light and dark appearances.
An illustration of a button in the light appearance with dark primary label text.
Primary label in the light appearance
An illustration of a button in the dark appearance with light secondary label text.
Secondary label in the dark appearance
Use system views to draw text fields and text views. System views and controls make your app’s text look good on all backgrounds, adjusting automatically for the presence or absence of vibrancy. When possible, use a system-provided view to display text instead of drawing the text yourself.
Platform considerations
macOS
When people choose the graphite accent colour in General settings, macOS causes window backgrounds to pick up colour from the current desktop picture. The result — called desktop tinting — is a subtle effect that helps windows blend more harmoniously with their surrounding content.
Include some transparency in custom component backgrounds when appropriate. Transparency lets your components pick up colour from the window background when desktop tinting is active, creating a visual harmony that can persist even when the desktop picture changes. To help achieve this harmony, add transparency only to a custom component that has a visible background or bezel, and only when the component is in a neutral state, such as state that doesn’t use colour. You don’t want to add transparency when the component is in a state that uses colour, because doing so can cause the component’s colour to fluctuate when the window background adjusts to a different location on the desktop or when the desktop picture changes


Icons

An effective icon is a graphic asset that expresses a single concept in ways people instantly understand.
A sketch of the Command key icon. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Apps and games use a variety of simple icons to help people understand the items, actions, and modes they can choose. Unlike app icons, which can use rich visual details like shading, texturing, and highlighting to evoke the app’s personality, an interface icon typically uses streamlined shapes and touches of colour to communicate a straightforward idea.
You can design interface icons — also called glyphs — or you can choose symbols from the SF Symbols app, using them as-is or customising them to suit your needs. Both interface icons and symbols use black and clear colours to define their shapes; the system can apply other colours to the black areas in each image. For guidance, see SF Symbols.
Best practices
Create a recognisable, highly simplified design. Too many details can make an interface icon confusing or unreadable. Strive for a simple, universal design that most people will recognise quickly. In general, icons work best when they use familiar visual metaphors that are directly related to the actions they initiate or content they represent.
Maintain visual consistency across all interface icons in your app. Whether you use only custom icons or mix custom and system-provided ones, all interface icons in your app need to use a consistent size, level of detail, stroke thickness (or weight), and perspective. Depending on the visual weight of an icon, you may need to adjust its dimensions to ensure that it appears visually consistent with other icons.
Diagram of four glyphs in a row. From the left, the glyphs are a camera, a heart, an envelope, and an alarm clock. Two horizontal dashed lines show the bottom and top boundaries of the row and a horizontal red line shows the midpoint. All four glyphs are solid black; some include interior detail lines in white. Parts of the alarm clock extend above the top dashed line because its lighter visual weight requires greater height to achieve balance with the other glyphs.
To help achieve visual consistency, adjust individual icon sizes as necessary…
Diagram of the same four glyphs shown above and the same horizontal dashed lines at top and bottom and horizontal red line through the middle. In this diagram, all four glyphs are solid grey; the interior detail lines are black to emphasise that all lines use the same weight.
…and use the same stroke weight in every icon.
In general, match the weights of interface icons and adjacent text. Unless you want to emphasise either the icons or the text, using the same weight for both gives your content a consistent appearance and level of emphasis.
If necessary, add padding to a custom interface icon to achieve optical alignment. Some icons — especially asymmetric ones — can look unbalanced when you centre them geometrically instead of optically. For example, the download icon shown below has more visual weight on the bottom than on the top, which can make it look too low if it’s geometrically centred.
Two images of a white arrow that points down to a white horizontal line segment within a black disk. The image on the right includes two horizontal pink bars — one between the top of the glyph and the top of the disk and the other between the bottom of the glyph and the bottom of the disk — that show the glyph is geometrically centred within the disk.
An asymmetric icon can look off centre even though it’s not.
In such cases, you can slightly adjust the position of the icon until it’s optically centred. When you create an asset that includes your adjustments as padding around an interface icon (as shown below on the right), you can optically centre the icon by geometrically centring the asset.
Two images of a white arrow that points down to a white horizontal line segment within a black disk. The image on the left includes the two horizontal pink bars in the same locations as in the previous illustration, but the glyph has been moved up by a few pixels. The image on the right includes a pink rectangle overlaid on top of the glyph to represent a padding area, which includes the extra pixels below the glyph.
Moving the icon a few pixels higher optically centres it; including the pixels in padding simplifies centring.
Adjustments for optical centring are typically very small, but they can have a big impact on your app’s appearance.
Two images of a white arrow that points down to a white horizontal line segment within a black disk. The glyph on the left is geometrically centred and the one on the right is optically centred.
Before optical centring (left) and after optical centring (right).
Provide a selected-state version of an interface icon only if necessary. You don’t need to provide selected and unselected appearances for an icon that’s used in standard system components such as toolbars, tab bars, and buttons. The system updates the visual appearance of the selected state automatically.
An image of two toolbar buttons that share a background. The left button shows the Filter icon in a selected state, using a blue tint colour for its background. The right button shows the More icon in an unselected state, using the default appearance for toolbar buttons.
In a toolbar, a selected icon receives the app’s accent colour.
Use inclusive images. Consider how your icons can be understandable and welcoming to everyone. Prefer depicting gender-neutral human figures and avoid images that might be hard to recognise across different cultures or languages. For guidance, see Inclusion.
Include text in your design only when it’s essential for conveying meaning. For example, using a character in an interface icon that represents text formatting can be the most direct way to communicate the concept. If you need to display individual characters in your icon, be sure to localise them. If you need to suggest a passage of text, design an abstract representation of it, and include a flipped version of the icon to use when the context is right-to-left. For guidance, see Right to left.
A partial screenshot of the SF Symbols app showing the info panel for the character symbol, which looks like the capital letter A. Below the image, the following eight localised versions of the symbol are listed: Latin, Arabic, Hebrew, Hindi, Japanese, Korean, Thai, and Chinese.
Create localised versions of an icon that displays individual characters.
A partial screenshot of the SF Symbols app showing the info panel for the text dot page symbol, which looks like three left-aligned horizontal lines inside a rounded rectangle. Below the image, the left-to-right and right-to-left localised versions are shown.
Create a flipped version of an icon that suggests reading direction.
If you create a custom interface icon, use a vector format like PDF or SVG. The system automatically scales a vector-based interface icon for high-resolution displays, so you don’t need to provide high-resolution versions of it. In contrast, PNG — used for app icons and other images that include effects like shading, textures, and highlighting — doesn’t support scaling, so you have to supply multiple versions for each PNG-based interface icon. Alternatively, you can create a custom SF Symbol and specify a scale that ensures the symbol’s emphasis matches adjacent text. For guidance, see SF Symbols.
Provide alternative text labels for custom interface icons. Alternative text labels — or accessibility descriptions — aren’t visible, but they let VoiceOver audibly describe what’s onscreen, simplifying navigation for people with visual disabilities. For guidance, see VoiceOver.
Avoid using replicas of Apple hardware products. Hardware designs tend to change frequently and can make your interface icons and other content appear dated. If you must display Apple hardware, use only the images available in Apple Design Resources or the SF Symbols that represent various Apple products.
Standard icons
For icons to represent common actions in menus, toolbars, buttons, and other places in interfaces across Apple platforms, you can use these SF Symbols.

Images

To make sure your artwork looks great on all devices you support, learn how the system displays content and how to deliver art at the appropriate scale factors.
A sketch of a photo, suggesting imagery. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Resolution
Different devices can display images at different resolutions. For example, a 2D device displays images according to the resolution of its screen.
A point is an abstract unit of measurement that helps visual content remain consistent regardless of how it's displayed. In 2D platforms, a point maps to a number of pixels that can vary according to the resolution of the display.
When creating bitmap images, you specify a scale factor which determines the resolution of an image. You can visualise scale factor by considering the density of pixels per point in 2D displays of various resolutions. For example, a scale factor of 1 (also called @1x) describes a 1:1 pixel density, where one pixel is equal to one point. High-resolution 2D displays have higher pixel densities, such as 2:1 or 3:1. A 2:1 density (called @2x) has a scale factor of 2, and a 3:1 density (called @3x) has a scale factor of 3. Because of higher pixel densities, high-resolution displays demand images with more pixels.
Image of a circle that's in standard resolution at scale factor of @1x, and is 10 by 10 pixels.
1x (10x10 px)
Image of a circle that's in high resolution at a scale factor of @2x, and is 20 by 20 pixels.
2x (20x20 px)
Image of a circle that's in high resolution at a scale factor of @3x, and is 30 by 30 pixels.
3x (30x30 px)
Provide high-resolution assets for all bitmap images in your app, for every device you support. As you add each image to your project's asset catalogue, identify its scale factor by appending "@1x," "@2x," or "@3x" to its filename. For additional scale factors, see Layout.
In general, design images at the lowest resolution and scale them up to create high-resolution assets. When you use resizable vectorized shapes, you might want to position control points at whole values so that they’re cleanly aligned at 1x. This positioning allows the points to remain cleanly aligned to the raster grid at higher resolutions, because 2x and 3x are multiples of 1x.
Formats
As you create different types of images, consider the following recommendations.
Image type
Format
Bitmap or raster work
De-interlaced PNG files
PNG graphics that don’t require full 24-bit colour
An 8-bit colour palette
Photos
JPEG files, optimised as necessary, or HEIC files
Stereo or spatial photos
Stereo HEIC
Flat icons, interface icons, and other flat artwork that requires high-resolution scaling
PDF or SVG files
Best practices
Include a colour profile with each image. Colour profiles help ensure that your app’s colours appear as intended on different displays. For guidance, see Colour management.
Always test images on a range of actual devices. An image that looks great at design time may appear pixelated, stretched, or compressed when viewed on various devices.
Platform considerations

Layout

A consistent layout that adapts to various contexts makes your experience more approachable and helps people enjoy their favourite apps and games on all their devices.
A sketch of a small rectangle in the upper-left quadrant of a larger rectangle, suggesting the position of a user interface element within a window. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Your app’s layout helps ground people in your content from the moment they open it. People expect familiar relationships between controls and content to help them use and discover your app’s features, and designing the layout to take advantage of this makes your app feel at home on the platform.
Apple provides templates, guides, and other resources that can help you integrate Apple technologies and design your apps and games to run on all Apple platforms. See Apple Design Resources.
Best practices
Group related items to help people find the information they want. For example, you might use negative space, background shapes, colours, materials, or separator lines to show when elements are related and to separate information into distinct areas. When you do so, ensure that content and controls remain clearly distinct.
Make essential information easy to find by giving it sufficient space. People want to view the most important information right away, so don’t obscure it by crowding it with nonessential details. You can make secondary information available in other parts of the window, or include it in an additional view.
Extend content to fill the screen or window. Make sure backgrounds and full-screen artwork extend to the edges of the display. Also ensure that scrollable layouts continue all the way to the bottom and the sides of the device screen. Controls and navigation components like sidebars and tab bars appear on top of content rather than on the same plane, so it’s important for your layout to take this into account.
When your content doesn’t span the full window, use a background extension view to provide the appearance of content behind the control layer on either side of the screen, such as beneath the sidebar or inspector. For developer guidance, see backgroundExtensionEffect() and UIBackgroundExtensionView.
Visual hierarchy
Differentiate controls from content. Take advantage of the Liquid Glass material to provide a distinct appearance for controls. Instead of a background, use a scroll edge effect to provide a transition between content and the control area. For guidance, see Scroll views.
Place items to convey their relative importance. People often start by viewing items in reading order — that is, from top to bottom and from the leading to trailing side — so it generally works well to place the most important items near the top and leading side of the window, display, or field of view. Be aware that reading order varies by language, and take right to left languages into account as you design.
Align components with one another to make them easier to scan and to communicate organisation and hierarchy. Alignment makes an app look neat and organised and can help people track content while scrolling or moving their eyes, making it easier to find information. Along with indentation, alignment can also help people understand an information hierarchy.
Take advantage of progressive disclosure to help people discover content that’s currently hidden. For example, if you can’t display all the items in a large collection at once, you need to indicate that there are additional items that aren’t currently visible. Depending on the platform, you might use a disclosure control, or display parts of items to hint that people can reveal additional content by interacting with the view, such as by scrolling.
Make controls easier to use by providing enough space around them and grouping them in logical sections. If unrelated controls are too close together — or if other content crowds them — they can be difficult for people to tell apart or understand what they do, which can make your app or game hard to use. For guidance, see Toolbars.
Adaptability
Every app and game needs to adapt when the device or system context changes. The system defines a collection of traits that characterise variations in the device environment that can affect the way your app or game looks. Using SwiftUI or Auto Layout can help you ensure that your interface adapts dynamically to these traits and other context changes; if you don't use these tools, you need to use alternative methods to do the work.
Here are some of the most common device and system variations you need to handle:
Different device screen sizes, resolutions, and colour spaces
Different device orientations (portrait/landscape)
Dynamic Type text-size changes
Locale-based internationalization features like left-to-right/right-to-left layout direction, date/time/number formatting, font variation, and text length
Design a layout that adapts gracefully to context changes while remaining recognizably consistent. People expect your experience to work well and remain familiar when they rotate their device, resize a window, add another display, or switch to a different device. You can help ensure an adaptable interface by respecting system-defined safe areas, margins, and guides (where available) and specifying layout modifiers to fine-tune the placement of views in your interface.
Be prepared for text-size changes. People appreciate apps and games that respond when they choose a different text size. When you support Dynamic Type — a feature that lets people choose the size of visible text — your app or game can respond appropriately when people adjust text size. To support Dynamic Type in your Unity-based game, use Apple's accessibility plug-in (for developer guidance, see Apple – Accessibility). For guidance on displaying text in your app, see Typography.
Preview your app on multiple devices, using different orientations, localisations, and text sizes. You can streamline the testing process by first testing versions of your experience that use the largest and the smallest layouts. Although it's generally best to preview features like wide-gamut colour on actual devices, you can use Xcode Simulator to check for clipping and other layout issues.
When necessary, scale artwork in response to display changes. For example, viewing your app or game in a different context — such as on a screen with a different aspect ratio — might make your artwork appear cropped, letterboxed, or pillarboxed. If this happens, don't change the aspect ratio of the artwork; instead, scale it so that important visual content remains visible.
Guides and safe areas
A layout guide defines a rectangular region that helps you position, align, and space your content on the screen. The system includes predefined layout guides that make it easy to apply standard margins around content and restrict the width of text for optimal readability. You can also define custom layout guides. For developer guidance, see UILayoutGuide and NSLayoutGuide.
A safe area defines the area within a view that isn't covered by a toolbar, tab bar, or other views a window might provide. Safe areas are essential for avoiding a device's interactive and display features. For developer guidance, see SafeAreaRegions and Positioning content relative to the safe area.
Respect key display and system features in each platform. When an app or game doesn’t accommodate such features, it doesn’t feel at home in the platform and may be harder for people to use. In addition to helping you avoid display and system features, safe areas can also help you account for interactive components like bars, dynamically repositioning content when sizes change.
For templates that include the guides and safe areas for each platform, see Apple Design Resources.
Platform considerations
macOS
Avoid placing controls or critical information at the bottom of a window. People often move windows so that the bottom edge is below the bottom of the screen.
Avoid displaying content within the camera housing at the top edge of the window. For developer guidance, see NSPrefersDisplaySafeAreaCompatibilityMode.

Materials

A material is a visual effect that creates a sense of depth, layering, and hierarchy between foreground and background elements.
A sketch of overlapping squares, suggesting the use of transparency to hint at background content. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Materials help visually separate foreground elements, such as text and controls, from background elements, such as content and solid colours. By allowing colour to pass through from background to foreground, a material establishes visual hierarchy to help people more easily retain a sense of place.
Apple platforms feature two types of materials: Liquid Glass, and standard materials. Liquid Glass is a dynamic material that unifies the design language across Apple platforms, allowing you to present controls and navigation without obscuring underlying content. In contrast to Liquid Glass, the standard materials help with visual differentiation within the content layer.
Liquid Glass
Liquid Glass forms a distinct functional layer for controls and navigation elements — like tab bars and sidebars — that floats above the content layer, establishing a clear visual hierarchy between functional elements and content. Liquid Glass allows content to scroll and peek through from beneath these elements to give the interface a sense of dynamism and depth, all while maintaining legibility for controls and navigation.
Don’t use Liquid Glass in the content layer. Liquid Glass works best when it provides a clear distinction between interactive elements and content, and including it in the content layer can result in unnecessary complexity and a confusing visual hierarchy. Instead, use standard materials for elements in the content layer, such as app backgrounds. An exception to this is for controls in the content layer with a transient interactive element like sliders and toggles; in these cases, the element takes on a Liquid Glass appearance to emphasise its interactivity when a person activates it.
Use Liquid Glass effects sparingly. Standard components from system frameworks pick up the appearance and behaviour of this material automatically. If you apply Liquid Glass effects to a custom control, do so sparingly. Liquid Glass seeks to bring attention to the underlying content, and overusing this material in multiple custom controls can provide a subpar user experience by distracting from that content. Limit these effects to the most important functional elements in your app. For developer guidance, see Applying Liquid Glass to custom views.
Only use clear Liquid Glass for components that appear over visually rich backgrounds. Liquid Glass provides two variants — regular and clear — that you can choose when building custom components or styling some system components. The appearance of these variants can differ in response to certain system settings, like if people choose a preferred look for Liquid Glass in their device’s display settings, or turn on accessibility settings that reduce transparency or increase contrast in the interface.
The regular variant blurs and adjusts the luminosity of background content to maintain legibility of text and other foreground elements. Scroll edge effects further enhance legibility by blurring and reducing the opacity of background content. Most system components use this variant. Use the regular variant when background content might create legibility issues, or when components have a significant amount of text, such as alerts, sidebars, or popovers.
A visual example of the regular variant of Liquid Glass, which appears darker when there is a dark background beneath it.
On dark background
A visual example of the regular variant of Liquid Glass, which appears lighter when there is a light background beneath it.
On light background
The clear variant is highly translucent, which is ideal for prioritising the visibility of the underlying content and ensuring visually rich background elements remain prominent. Use this variant for components that float above media backgrounds — such as photos and videos — to create a more immersive content experience.
A visual example of the clear variant of Liquid Glass, which allows the visual detail of the background beneath it to show through.
For optimal contrast and legibility, determine whether to add a dimming layer behind components with clear Liquid Glass:
If the underlying content is bright, consider adding a dark dimming layer of 35% opacity. For developer guidance, see clear.
If the underlying content is sufficiently dark, or if you use standard media playback controls from AVKit that provide their own dimming layer, you don’t need to apply a dimming layer.
For guidance about the use of colour, see Liquid Glass colour.
Standard materials
Use standard materials and effects — such as blur, vibrancy, and blending modes — to convey a sense of structure in the content beneath Liquid Glass.
Choose materials and effects based on semantic meaning and recommended usage. Avoid selecting a material or effect based on the apparent colour it imparts to your interface, because system settings can change its appearance and behaviour. Instead, match the material or vibrancy style to your specific use case.
Help ensure legibility by using vibrant colours on top of materials. When you use system-defined vibrant colours, you don’t need to worry about colours seeming too dark, bright, saturated, or low contrast in different contexts. Regardless of the material you choose, use vibrant colours on top of it. For guidance, see System colours.
An illustration of a Share button with a translucent background material and a symbol. The symbol uses the systemGray3 colour and is difficult to see against the background material.
Poor contrast between the material and systemGray3 label
An X in a circle to indicate incorrect usage
An illustration of a Share button with a translucent background material and a symbol. The symbol uses vibrant colour and is clearly visible against the background material.
Good contrast between the material and vibrant colour label
A checkmark in a circle to indicate correct usage
Consider contrast and visual separation when choosing a material to combine with blur and vibrancy effects. For example, consider that:
Thicker materials, which are more opaque, can provide better contrast for text and other elements with fine features.
Thinner materials, which are more translucent, can help people retain their context by providing a visible reminder of the content that’s in the background.
For developer guidance, see Material.
Platform considerations
Systems also define vibrant colours for labels, fills, and separators that are specifically designed to work with each material. Labels and fills both have several levels of vibrancy; separators have one level. The name of a level indicates the relative amount of contrast between an element and the background: The default level has the highest contrast, whereas quaternary (when it exists) has the lowest contrast.
Except for quaternary, you can use the following vibrancy values for labels on any material. In general, avoid using quaternary on top of the thin and ultraThin materials, because the contrast is too low.
UIVibrancyEffectStyle.label (default)
UIVibrancyEffectStyle.secondaryLabel
UIVibrancyEffectStyle.tertiaryLabel
UIVibrancyEffectStyle.quaternaryLabel
You can use the following vibrancy values for fills on all materials.
UIVibrancyEffectStyle.fill (default)
UIVibrancyEffectStyle.secondaryFill
UIVibrancyEffectStyle.tertiaryFill
The system provides a single, default vibrancy value for a separator, which works well on all materials.
macOS
macOS provides several standard materials with designated purposes, and vibrant versions of all system colours. For developer guidance, see NSVisualEffectView.Material.
Choose when to allow vibrancy in custom views and controls. Depending on configuration and system settings, system views and controls use vibrancy to make foreground content stand out against any background. Test your interface in a variety of contexts to discover when vibrancy enhances the appearance and improves communication.
Choose a background blending mode that complements your interface design. macOS defines two modes that blend background content: behind window and within window. For developer guidance, see NSVisualEffectView.BlendingMode.

Motion

Beautiful, fluid motions bring the interface to life, conveying status, providing feedback and instruction, and enriching the visual experience of your app or game.
A sketch of three overlapping diamonds, suggesting the movement of an element from left to right. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Many system components automatically include motion, letting you offer familiar and consistent experiences throughout your app or game. System components might also adjust their motion in response to factors like accessibility settings or different input methods. For example, the movement of Liquid Glass responds to direct touch interaction with greater emphasis to reinforce the feeling of a tactile experience, but produces a more subdued effect when a person interacts using a trackpad.
If you design custom motion, follow the guidelines below.
Best practices
Add motion purposefully, supporting the experience without overshadowing it. Don’t add motion for the sake of adding motion. Gratuitous or excessive animation can distract people and may make them feel disconnected or physically uncomfortable.
Make motion optional. Not everyone can or wants to experience the motion in your app or game, so it’s essential to avoid using it as the only way to communicate important information. To help everyone enjoy your app or game, supplement visual feedback by also using alternatives like haptics and audio to communicate.
Providing feedback
Strive for realistic feedback motion that follows people’s gestures and expectations. In nongame apps, accurate, realistic motion can help people understand how something works, but feedback motion that doesn’t make sense can make them feel disoriented. For example, if someone reveals a view by sliding it down from the top, they don’t expect to dismiss the view by sliding it to the side.
Aim for brevity and precision in feedback animations. When animated feedback is brief and precise, it tends to feel lightweight and unobtrusive, and it can often convey information more effectively than prominent animation. For example, when a game displays a succinct animation that's precisely tied to a successful action, players can instantly get the message without being distracted from their gameplay.
In apps, generally avoid adding motion to UI interactions that occur frequently. The system already provides subtle animations for interactions with standard interface elements. For a custom element, you generally want to avoid making people spend extra time paying attention to unnecessary motion every time they interact with it.
Let people cancel motion. As much as possible, don’t make people wait for an animation to complete before they can do anything, especially if they have to experience the animation more than once.
Consider using animated symbols where it makes sense. When you use SF Symbols 5 or later, you can apply animations to SF Symbols or custom symbols. For guidance, see Animations.
Leveraging platform capabilities
Make sure your game’s motion looks great by default on each platform you support. In most games, maintaining a consistent frame rate of 30 to 60 fps typically results in a smooth, visually appealing experience. For each platform you support, use the device’s graphics capabilities to enable default settings that let people enjoy your game without first having to change those settings.
Let people customise the visual experience of your game to optimise performance or battery life. For example, consider letting people switch between power modes when the system detects the presence of an external power source.

Privacy

Privacy is paramount: it’s critical to be transparent about the privacy-related data and resources you require and essential to protect the data people allow you to access.
A sketch of an upright hand, suggesting protection. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
People use their devices in very personal ways and they expect apps to help them preserve their privacy.
When you submit a new or updated app, you must provide details about your privacy practices and the privacy-relevant data you collect so the App Store can display the information on your product page. (You can manage this information at any time in App Store Connect.) People use the privacy details on your product page to make an informed decision before they download your app. To learn more, see App privacy details on the App Store.
A screenshot of the App Privacy screen in an app’s App Store product page. The top card in the screen is titled Data Used to Track You and lists contact info, other data, and identifiers. The bottom card is titled Data Linked to You and lists health and fitness, financial info, contact info, purchases, location, and contacts.
An app’s App Store product page helps people understand the app’s privacy practices before they download it.
Best practices
Request access only to data that you actually need. Asking for more data than a feature needs — or asking for data before a person shows interest in the feature — can make it hard for people to trust your app. Give people precise control over their data by making your permission requests as specific as possible.
Be transparent about how your app collects and uses people’s data. People are less likely to be comfortable sharing data with your app if they don’t understand exactly how you plan to use it. Always respect people’s choices to use system features like Hide My Email and Mail Privacy Protection, and be sure you understand your obligations with regard to app tracking. To learn more about Apple privacy features, see Privacy; for developer guidance, see User privacy and data use.
Process data on the device where possible. You can take advantage of device capabilities and custom models to process data right on the device, helping you avoid lengthy and potentially risky round trips to a remote server.
Adopt system-defined privacy protections and follow security best practices. For example, you can rely on CloudKit to provide encryption and key management for additional data types, like strings, numbers, and dates.
Requesting permission
Here are several examples of the things you must request permission to access:
Personal data, including location, health, financial, contact, and other personally identifying information
User-generated content like emails, messages, calendar data, contacts, gameplay information, Apple Music activity, HomeKit data, and audio, video, and photo content
Protected resources like Bluetooth peripherals, home automation features, Wi-Fi connections, and local networks
Device capabilities like camera and microphone
The device’s advertising identifier, which supports app tracking
The system provides a standard alert that lets people view each request you make. You supply copy that describes why your app needs access, and the system displays your description in the alert. People can also view the description — and update their choice — in Settings > Privacy.
Request permission only when your app clearly needs access to the data or resource. It’s natural for people to be suspicious of a request for personal information or access to a device capability, especially if there’s no obvious need for it. Ideally, wait to request permission until people actually use an app feature that requires access. For example, you can use the location button to give people a way to share their location after they indicate interest in a feature that needs that information.
Avoid requesting permission at launch unless the data or resource is required for your app to function. People are less likely to be bothered by a launch-time request when it's obvious why you're making it. For example, people understand that a navigation app needs access to their location before they can benefit from it.
Write copy that clearly describes how your app uses the ability, data, or resource you’re requesting. The standard alert displays your copy (called a purpose string or usage description string) after your app name and before the buttons people use to grant or deny their permission. Aim for a brief, complete sentence that’s straightforward, specific, and easy to understand. Use sentence case, avoid passive voice, and include a period at the end. For developer guidance, see Requesting access to protected resources and App Tracking Transparency.
Example purpose string
Notes
A checkmark in a circle to indicate a correct example.
The app records during the night to detect snoring sounds.
An active sentence that clearly describes how and why the app collects the data.
An X in a circle to indicate an incorrect example.
Microphone access is needed for a better experience.
A passive sentence that provides a vague, undefined justification.
An X in a circle to indicate an incorrect example.
Turn on microphone access.
An imperative sentence that doesn’t provide any justification.
Here are several examples of the standard system alert:
Example 1
Example 2
Example 3
A screenshot of a permission alert for a social media app displaying a purpose string that reads Allow Social Media to access your location? Turning on location  will allow us to show you nearby post locations. Below the string is a small map image containing the Precise On notice and below the map are three buttons in a stack. From the top, the buttons are titled Allow Once, Allow While Using App, and Don’t Allow.
Pre-alert screens, windows, or views
Ideally, the current context helps people understand why you’re requesting their permission. If it’s essential to provide additional details, you can display a custom screen or window before the system alert appears. The following guidelines apply to custom views that display before system alerts that request permission to access protected data and resources, including camera, microphone, location, contact, calendar, and tracking.
Include only one button and make it clear that it opens the system alert. People can feel manipulated when a custom screen or window also includes a button that doesn’t open the alert because the experience diverts them from making their choice. Another type of manipulation is using a term like “Allow” to title the custom screen’s button. If the custom button seems similar in meaning and visual weight to the allow button in the alert, people can be more likely to choose the alert’s allow button without meaning to. Use a term like “Continue” or “Next” to title the single button in your custom screen or window, clarifying that its action is to open the system alert.
A screenshot of an app's pre-alert screen that reads Turning on location services allows us to provide features like: alerts when your friends are nearby, news of events happening near you, tagging and sharing your location. You can change this later in the Settings app. Below the text is a button titled Next.
A checkmark in a circle to indicate a correct example.
Don’t include additional actions in your custom screen or window. For example, don’t provide a way for people to leave the screen or window without viewing the system alert — like offering an option to close or cancel.
A screenshot of an app’s pre-alert screen that includes a button titled Cancel that appears below the Next button.
An X in a circle to indicate an incorrect example.
Don’t include an option to cancel.
A screenshot of an app’s pre-alert screen that includes a Close button in the top-left corner. The Next button appears near the bottom of the screen.
An X in a circle to indicate an incorrect example.
Don’t include an option to close the view.
Tracking requests
App tracking is a sensitive issue. In some cases, it might make sense to display a custom screen or window that describes the benefits of tracking. If you want to perform app tracking as soon as people launch your app, you must display the system-provided alert before you collect any tracking data.
Never precede the system-provided alert with a custom screen or window that could confuse or mislead people. People sometimes tap quickly to dismiss alerts without reading them. A custom messaging screen, window, or view that takes advantage of such behaviours to influence choices will lead to rejection by App Store review.
There are several prohibited custom-screen designs that will cause rejection. Some examples are offering incentives, displaying a screen or window that looks like a request, displaying an image of the alert, and annotating the screen behind the alert (as shown below). To learn more, see App Review Guidelines: 5.1.1 (iv).
Incentive
Imitation request
Alert image
Alert annotation
A screenshot of an app’s pre-tracking message that reads Allow tracking and get a $100 credit toward your next purchase. Below the text is an image of a dollar sign inside a circle. Below the image is a button titled Get $100 credit.
An X in a circle to indicate an incorrect example.
Don’t offer incentives for granting the request. You can’t offer people compensation for granting their permission, and you can’t withhold functionality or content or make your app unusable until people allow you to track them.
Location button
Core Location provides a button so people can grant your app temporary authorisation to access their location at the moment a task needs it. A location button's appearance can vary to match your app's UI and it always communicates the action of location sharing in a way that's instantly recognisable.
An image of a lozenge-shaped blue button that displays a white location indicator — that is, a narrow arrow head shape that points to the top right — followed by the text Current Location.
The first time people open your app and tap a location button, the system displays a standard alert. The alert helps people understand how using the button limits your app’s access to their location, and reminds them of the location indicator that appears when sharing starts.
A screenshot of the alert displayed by the location button that appears on top of a background image showing a partial map. The alert reads Allow Social Media to access your location? Turning on location  will allow us to show you nearby post locations. Below this text the alert displays a small image of the map, zoomed in to show part of Cupertino. Below the map are three buttons; from the top the titles are Allow Once, Allow While Using App, and Don't Allow.
After people confirm their understanding of the button’s action, simply tapping the location button gives your app one-time permission to access their location. Although each one-time authorisation expires when people stop using your app, they don’t need to reconfirm their understanding of the button’s behaviour.
Note
If your app has no authorisation status, tapping the location button has the same effect as when a person chooses Allow Once in the standard alert. If people previously chose While Using the App, tapping the location button doesn’t change your app’s status. For developer guidance, see LocationButton (SwiftUI) and CLLocationButton (Swift).
Consider using the location button to give people a lightweight way to share their location for specific app features. For example, your app might help people attach their location to a message or post, find a store, or identify a building, plant, or animal they’ve encountered in their location. If you know that people often grant your app Allow Once permission, consider using the location button to help them benefit from sharing their location without having to repeatedly interact with the alert.
Consider customising the location button to harmonize with your UI. Specifically, you can:
Choose the system-provided title that works best with your feature, such as “Current Location” or “Share My Current Location.”
Choose the filled or outlined location glyph.
Select a background colour and a colour for the title and glyph.
Adjust the button’s corner radius.
To help people recognise and trust location buttons, you can’t customise the button’s other visual attributes. The system also ensures a location button remains legible by warning you about problems like low-contrast colour combinations or too much translucency. In addition to fixing such problems, you’re responsible for making sure the text fits in the button — for example, button text needs to fit without truncation at all accessibility text sizes and when translated into other languages.
Important
If the system identifies consistent problems with your customised location button, it won’t give your app access to the device location when people tap it. Although such a button can perform other app-specific actions, people may lose trust in your app if your location button doesn’t work as they expect.
Protecting data
Protecting people’s information is paramount. Give people confidence in your app’s security and help preserve their privacy by taking advantage of system-provided security technologies when you need to store information locally, authorise people for specific operations, and transport information across a network.
Here are some high-level guidelines.
Avoid relying solely on passwords for authentication. Where possible, use passkeys to replace passwords. If you need to continue using passwords for authentication, augment security by requiring two-factor authentication (for developer guidance, see Securing Logins with iCloud Keychain Verification Codes). To further protect access to apps that people keep logged in on their device, use biometric identification like Face ID, Optic ID, or Touch ID. For developer guidance, see Local Authentication.
Store sensitive information in a keychain. A keychain provides a secure, predictable user experience when handling someone’s private information. For developer guidance, see Keychain services.
Never store passwords or other secure content in plain-text files. Even if you restrict access using file permissions, sensitive information is much safer in an encrypted keychain.
Avoid inventing custom authentication schemes. If your app requires authentication, prefer system-provided features like passkeys, Sign in with Apple or Password AutoFill. For related guidance, see Managing accounts.
Platform considerations
macOS
Sign your app with a valid Developer ID. If you choose to distribute your app outside the store, signing your app with Developer ID identifies you as an Apple developer and confirms that your app is safe to use. For developer guidance, see Xcode Help.
Protect people’s data with app sandboxing. Sandboxing provides your app with access to system resources and user data while protecting it from malware. All apps submitted to the Mac App Store require sandboxing. For developer guidance, see Configuring the macOS App Sandbox.
Avoid making assumptions about who is signed in. Because of fast user switching, multiple people may be active on the same system.


SF Symbols

SF Symbols provides thousands of consistent, highly configurable symbols that integrate seamlessly with the San Francisco system font, automatically aligning with text in all weights and sizes.
A sketch of the SF Symbols icon. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
You can use a symbol to convey an object or concept wherever interface icons can appear, such as in toolbars, tab bars, context menus, and within text.
Availability of individual symbols and features varies based on the version of the system you’re targeting. Symbols and symbol features introduced in a given year aren’t available in earlier operating systems.
Visit SF Symbols to download the app and browse the full set of symbols. Be sure to understand the terms and conditions for using SF Symbols, including the prohibition against using symbols — or images that are confusingly similar — in app icons, logos, or any other trademarked use. For developer guidance, see Configuring and displaying symbol images in your UI.
Rendering modes
SF Symbols provides four rendering modes — monochrome, hierarchical, palette, and multicolor — that give you multiple options when applying colour to symbols. For example, you might want to use multiple opacities of your app’s accent colour to give symbols depth and emphasis, or specify a palette of contrasting colours to display symbols that coordinate with various colour schemes.
To support the rendering modes, SF Symbols organizes a symbol’s paths into distinct layers. For example, the cloud.sun.rain.fill symbol consists of three layers: the primary layer contains the cloud paths, the secondary layer contains the paths that define the sun and its rays, and the tertiary layer contains the raindrop paths.
An image of the cloud sun rain fill symbol. The cloud is black and the raindrops and sun are grey to indicate that the cloud is in the primary layer.
Primary
An image of the cloud sun rain fill symbol. The sun is black and the raindrops and cloud are grey to indicate that the sun is in the secondary layer.
Secondary
An image of the cloud sun rain fill symbol. The raindrops are black and the sun and cloud are grey to indicate that the raindrops are in the primary layer.
Tertiary
Depending on the rendering mode you choose, a symbol can produce various appearances. For example, Hierarchical rendering mode assigns a different opacity of a single colour to each layer, creating a visual hierarchy that gives depth to the symbol.
An image of the cloud sun rain fill symbol that uses three different opacities of the system blue colour in the symbol’s three different layers: the cloud is fully opaque, the sun is about 50% opaque, and the raindrops are about 25% opaque.
To learn more about supporting rendering modes in custom symbols, see Custom symbols.
SF Symbols supports the following rendering modes.
Monochrome — Applies one colour to all layers in a symbol. Within a symbol, paths render in the colour you specify or as a transparent shape within a colour-filled path.
A diagram showing a row of eight symbols, all of which use a single opacity of the system blue colour.
Hierarchical — Applies one colour to all layers in a symbol, varying the colour’s opacity according to each layer’s hierarchical level.
A diagram showing a row of eight symbols, each of which uses different opacities of the system blue colour. From the left, the square and arrow up symbol uses full opacity for the arrow and low opacity in the square. Next, folder badge plus uses full opacity for the badge and low opacity for the folder. Trash slash uses full opacity for the slash and low opacity for the can. Calendar day timeline right uses full opacity for the horizontal indicator and low opacity for the square and dots. List number uses full opacity for the column of numbers and low opacity for the horizontal lines. Text format A B C dotted underline uses full opacity for the dots under the low-opacity letters. iPhone radio waves left and right uses full opacity for the device outline, mid opacity in the screen area, and low opacity for the radio wave lines. Lastly, the PC symbol uses full opacity for the device outline and the onscreen sad face and horizontal lines and mid opacity in the screen background.
Palette — Applies two or more colours to a symbol, using one colour per layer. Specifying only two colours for a symbol that defines three levels of hierarchy means the secondary and tertiary layers use the same colour.
A diagram showing a row of eight symbols, each of which uses a combination of grey and the system blue colour. From the left, the square and arrow up symbol uses blue for the arrow and light grey for the square. Next, folder badge plus uses blue for the badge and light grey for the folder. Trash slash uses blue for the slash and light grey for the can. Calendar day timeline right uses blue for the horizontal indicator and light grey for the square and dots. List number uses blue for the column of numbers and light grey for the horizontal lines. Text format A B C dotted underline uses blue for the dots under the light grey letters. iPhone radio waves left and right uses blue for the device outline, medium grey in the screen area, and light grey for the radio wave lines. Lastly, the PC symbol uses blue for the device outline and the onscreen sad face and horizontal lines and medium grey in the screen background.
Multicolor — Applies intrinsic colours to some symbols to enhance meaning. For example, the leaf symbol uses green to reflect the appearance of leaves in the physical world, whereas the trash.slash symbol uses red to signal data loss. Some multicolor symbols include layers that can receive other colours.
A diagram showing a row of eight symbols, using combinations of various colours. From the left, the square and arrow up symbol uses blue for all lines. Next, folder badge plus uses green for the badge and blue for the folder. Trash slash uses red for both the slash and the can. Calendar day timeline right uses red for the horizontal indicator, dark grey for the square, and light grey for the dots. List number uses black for the column of numbers and medium grey for the horizontal lines. Text format A B C dotted underline uses red for the dots under the black letters. iPhone radio waves left and right uses blue for all lines. Lastly, the PC symbol uses yellow for the device outline, white for the onscreen sad face and horizontal lines, and blue in the screen background.
Regardless of rendering mode, using system-provided colours ensures that symbols automatically adapt to accessibility accommodations and appearance modes like vibrancy and Dark Mode. For developer guidance, see renderingMode(_:).
Confirm that a symbol’s rendering mode works well in every context. Depending on factors like the size of a symbol and its contrast with the current background colour, different rendering modes can affect how well people can discern the symbol’s details. You can use the automatic setting to get a symbol’s preferred rendering mode, but it’s still a good idea to check the results for places where a different rendering mode might improve a symbol’s legibility.
Gradients
In SF Symbols 7 and later, gradient rendering generates a smooth linear gradient from a single source colour. You can use gradients across all rendering modes for both system and custom colours and for custom symbols. Gradients render for symbols of any size, but look best at larger sizes.
The sun symbol with a solid yellow fill.
Solid fill
The sun symbol with a gradient fill derived from a single yellow source colour. The gradient colour is bright on the left edge of the symbol, and subtly darkens as it approaches the right edge.
Gradient fill
Variable colour
With variable colour, you can represent a characteristic that can change over time — like capacity or strength — regardless of rendering mode. To visually communicate such a change, variable colour applies colour to different layers of a symbol as a value reaches different thresholds between zero and 100 percent.
For example, you could use variable colour with the speaker.wave.3 symbol to communicate three different ranges of sound — plus the state where there’s no sound — by mapping the layers that represent the curved wave paths to different ranges of decibel values. In the case of no sound, no wave layers get colour. In all other cases, a wave layer receives colour when the sound reaches a threshold the system defines based on the number of nonzero states you want to represent.
A diagram showing four versions of the speaker wave three symbol, each of which displays colour in a different number of wave paths. From the left, the number of waves with colour is zero, one, two, and three.
Sometimes, it can make sense for some of a symbol’s layers to opt out of variable colour. For example, in the speaker.wave.3 symbol shown above, the layer that contains the speaker path doesn’t receive variable colour because a speaker doesn’t change as the sound level changes. A symbol can support variable colour in any number of layers.
Use variable colour to communicate change — don’t use it to communicate depth. To convey depth and visual hierarchy, use Hierarchical rendering mode to elevate certain layers and distinguish foreground and background elements in a symbol.
Weights and scales
SF Symbols provides symbols in a wide range of weights and scales to help you create adaptable designs.
A diagram showing the square and arrow up symbol in all 27 weights and scales.
Each of the nine symbol weights — from ultralight to black — corresponds to a weight of the San Francisco system font, helping you achieve precise weight matching between symbols and adjacent text, while supporting flexibility for different sizes and contexts.
Each symbol is also available in three scales: small, medium (the default), and large. The scales are defined relative to the cap height of the San Francisco system font.
A diagram showing the first of three images of the plus circle symbol followed by the capitalized word add. In each image, the word uses the same size, but the symbol uses a different size. The symbol size is small in this image. Two parallel horizontal lines appear across all three images. The top line shows the height of the capital letter A and the bottom line is the baseline under the word add. In this small symbol, the circle touches both lines.
Small
The second of three images of the plus circle symbol followed by the capitalized word add. In this medium symbol, the circle extends slightly above and below the lines.
Medium
The third of three images of the plus circle symbol followed by the capitalized word add. In this large symbol, the vertical line of the plus sign almost touches both lines.
Large
Specifying a scale lets you adjust a symbol’s emphasis compared to adjacent text, without disrupting the weight matching with text that uses the same point size. For developer guidance, see imageScale(_:) (SwiftUI), UIImage.SymbolScale (UIKit), and NSImage.SymbolConfiguration (AppKit).
Design variants
SF Symbols defines several design variants — such as fill, slash, and enclosed — that can help you communicate precise states and actions while maintaining visual consistency and simplicity in your UI. For example, you could use the slash variant of a symbol to show that an item or action is unavailable, or use the fill variant to indicate selection.
Outline is the most common variant in SF Symbols. An outlined symbol has no solid areas, resembling the appearance of text. Most symbols are also available in a fill variant, in which the areas within some shapes are solid.
In addition to outline and fill, SF Symbols also defines variants that include a slash or enclose a symbol within a shape like a circle, square, or rectangle. In many cases, enclosed and slash variants can combine with outline or fill variants.
A diagram showing two rows of the same five symbols. In the top row, every symbol uses the outline variant; the bottom row shows the fill variant of each symbol. From the left, the symbols are heart, heart slash, heart circle, heart square, and a heart in a rectangle.
SF Symbols provides many variants for specific languages and writing systems, including Latin, Arabic, Hebrew, Hindi, Thai, Chinese, Japanese, Korean, Cyrillic, Devanagari, and several Indic numeral systems. Language- and script-specific variants adapt automatically when the device language changes. For guidance, see Images.
A diagram with eight rows of the same twelve symbols, where each row shows a localised version of the symbol. From the left the symbols are doc rich text, doc rich text fill, character book closed, character book closed fill, character bubble, character bubble fill, character, text format superscript, text format subscript, text format size, character text box, and character cursor I beam.
Symbol variants support a range of design goals. For example:
The outline variant works well in toolbars, lists, and other places where you display a symbol alongside text.
Symbols that use an enclosing shape — like a square or circle — can improve legibility at small sizes.
The solid areas in a fill variant tend to give a symbol more visual emphasis, making it a good choice for tab bars and swipe actions and places where you use an accent colour to communicate selection.
In many cases, the view that displays a symbol determines whether to use outline or fill, so you don't have to specify a variant. For example, a tab bar prefers the fill variant, whereas a toolbar takes the outline variant.
Animations
SF Symbols provides a collection of expressive, configurable animations that enhance your interface and add vitality to your app. Symbol animations help communicate ideas, provide feedback in response to people’s actions, and signal changes in status or ongoing activities.
Animations work on all SF Symbols in the library, in all rendering modes, weights, and scales, and on custom symbols. For considerations when animating custom symbols, see Custom symbols. You can control the playback of an animation, whether you want the animation to run from start to finish, or run indefinitely, repeating its effect until a condition is met. You can customise behaviours, like changing the playback speed of an animation or determining whether to reverse an animation before repeating it. For developer guidance, see Symbols and SymbolEffect.
Appear — Causes a symbol to gradually emerge into view.

Play
Disappear — Causes a symbol to gradually recede out of view.

Play
Bounce — Briefly scales a symbol with an elastic-like movement that goes either up or down and then returns to the symbol’s initial state. The bounce animation plays once by default and can help communicate that an action occurred or needs to take place.


Play
Scale — Changes the size of a symbol, increasing or decreasing its scale. Unlike the bounce animation, which returns the symbol to its original state, the scale animation persists until you set a new scale or remove the effect. You might use the scale animation to draw people’s attention to a selected item or as feedback when people choose a symbol.

Play
Pulse — Varies the opacity of a symbol over time. This animation automatically pulses only the layers within a symbol that are annotated to pulse, and optionally can pulse all layers within a symbol. You might use the pulse animation to communicate ongoing activity, playing it continuously until a condition is met.

Play
Variable colour — Incrementally varies the opacity of layers within a symbol. This animation can be cumulative or iterative. When cumulative, colour changes persist for each layer until the animation cycle is complete. When iterative, colour changes occur one layer at a time. You might use variable colour to communicate progress or ongoing activity, such as playback, connecting, or broadcasting. You can customise the animation to autoreverse — meaning reverse the animation to the starting point and replay the sequence — as well as hide inactive layers rather than reduce their opacity.
The arrangement of layers within a symbol determines how variable colour behaves during a repeating animation. Symbols with layers that are arranged linearly where the start and end points don’t meet are annotated as open loop. Symbols with layers that follow a complete shape where the start and end points do meet, like in a circular progress indicator, are annotated as closed loop. Variable colour animations for symbols with closed loop designs feature seamless, continuous playback.

Play
Replace — Replaces one symbol with another. The replace animation works between arbitrary symbols and across all weights and rendering modes. This animation features three configurations:
Down-up, where the outgoing symbol scales down and the incoming symbol scales up, communicating a change in state.
Up-up, where both the outgoing and incoming symbols scale up. This configuration communicates a change in state that includes a sense of forward progression.
Off-up, where the outgoing symbol hides immediately and the incoming symbol scales up. This configuration communicates a state change that emphasizes the next available state or action.

Play
From left to right: down-up, up-up, off-up
Magic Replace — Performs a smart transition between two symbols with related shapes. For example, slashes can draw on and off, and badges can appear or disappear, or you can replace them independently of the base symbol. Magic Replace is the new default replace animation, but doesn’t occur between unrelated symbols; the default down-up animation occurs instead. You can choose a custom direction for the fallback animation in these situations if you prefer one other than the default.

Play
Wiggle — Moves the symbol back and forth along a directional axis. You might use the wiggle animation to highlight a change or a call to action that a person might overlook. Wiggle can also add a dynamic emphasis to an interaction or reinforce what the symbol is representing, such as when an arrow points in a specific direction.

Play
Breathe — Smoothly increases and decreases the presence of a symbol, giving it a living quality. You might use the breathe animation to convey status changes, or signal that an activity is taking place, like an ongoing recording session. Breathe is similar to pulse; however pulse animates by changing opacity alone, while breathe changes both opacity and size to convey ongoing activity.


Play
Rotate — Rotates the symbol to act as a visual indicator or imitate an object’s behaviour in the real world. For example, when a task is in progress, rotation confirms that it’s working as expected. The rotate animation causes some symbols to rotate entirely, while in others only certain parts of the symbol rotate. Symbols like the desk fan, for example, use the By Layer rotation option to spin only the fan blades.


Play
Draw On / Draw Off — In SF Symbols 7 and later, draws the symbol along a path through a set of guide points, either from offscreen to onscreen (Draw On) or from onscreen to offscreen (Draw Off). You can draw all layers at once, stagger them, or draw each layer one at a time. You might use the draw animation to convey progress, as with a download, or to reinforce the meaning of a symbol, like a directional arrow.
Apply symbol animations judiciously. While there’s no limit to how many animations you can add to a view, too many animations can overwhelm an interface and distract people.
Make sure that animations serve a clear purpose in communicating a symbol’s intent. Each type of animation has a discrete movement that communicates a certain type of action or elicits a certain response. Consider how people might interpret an animated symbol and whether the animation, or combination of animations, might be confusing.
Use symbol animations to communicate information more efficiently. Animations provide visual feedback, reinforcing that something happened in your interface. You can use animations to present complex information in a simple way and without taking up a lot of visual space.
Consider your app’s tone when adding animations. When animating a symbol, think about what the animation can convey and how that might align with your brand identity and your app’s overall style and tone. For guidance, see Branding.
Custom symbols
If you need a symbol that SF Symbols doesn’t provide, you can create your own. To create a custom symbol, first export the template for a symbol that’s similar to the design you want, then use a vector-editing tool to modify it. For developer guidance, see Creating custom symbol images for your app.
Important
SF Symbols includes copyrighted symbols that depict Apple products and features. You can display these symbols in your app, but you can’t customise them. To help you identify a noncustomizable symbol, the SF Symbols app badges it with an Info icon; to help you use the symbol correctly, the inspector pane describes its usage restrictions.
Using a process called annotating, you can assign a specific colour — or a specific hierarchical level, such as primary, secondary, or tertiary — to each layer in a custom symbol. Depending on the rendering modes you support, you can use a different mode in each instance of the symbol in your app.
Use the template as a guide. Create a custom symbol that’s consistent with the ones the system provides in level of detail, optical weight, alignment, position, and perspective. Strive to design a symbol that is:
Simple
Recognisable
Inclusive
Directly related to the action or content it represents
For guidance, see Icons.
Assign negative side margins to your custom symbol if necessary. SF Symbols supports negative side margins to aid optical horizontal alignment when a symbol contains a badge or other elements that increase its width. For example, negative side margins can help you horizontally align a stack of folder symbols, some of which include a badge. The name of each margin includes the relevant configuration — such as “left-margin-Regular-M” — so be sure to use this naming pattern if you add margins to your custom symbols.
Optimise layers to use animations with custom symbols. If you want to animate your symbol by layer, make sure to annotate the layers in the SF Symbols app. The Z-order determines the order that you want to apply colours to the layers of a variable colour symbol, and you can choose whether to animate those changes from front-to-back, or back-to-front. You can also animate by layer groups to have related layers move together.
Test animations for custom symbols. It’s important to test your custom symbols with all of the animation presets because the shapes and paths might not appear how you expect when the layers are in motion. To get the most out of this feature, consider drawing your custom symbols with whole shapes. For example, a custom symbol similar to the person.2.fill symbol doesn’t need to create a cutout for the shape representing the person on the left. Instead, you can draw the full shape of the person, and in addition to that, draw an offset path of the person on the right to help represent the gap between them. You can later annotate this offset path as an erase layer to render the symbol as you want. This method of drawing helps preserve additional layer information that allows for animations to perform as you expect.
Avoid making custom symbols that include common variants, such as enclosures or badges. The SF Symbols app offers a component library for creating variants of your custom symbol. Using the component library allows you to create commonly used variants of your custom symbol while maintaining design consistency with the included SF Symbols.
Provide alternative text labels for custom symbols. Alternative text labels — or accessibility descriptions — let VoiceOver describe visible UI and content, making navigation easier for people with visual disabilities. For guidance, see VoiceOver.
Don’t design replicas of Apple products. Apple products are copyrighted and you can’t reproduce them in your custom symbols. Also, you can’t customise a symbol that SF Symbols identifies as representing an Apple feature or product.
Platform considerations


Typography

Your typographic choices can help you display legible text, convey an information hierarchy, communicate important content, and express your brand or style.
A sketch of a small letter A to the left of a large letter A, suggesting the use of typography to convey hierarchical information. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Ensuring legibility
Use font sizes that most people can read easily. People need to be able to read your content at various viewing distances and under a variety of conditions. Follow the recommended default and minimum text sizes for your platform — for both custom and system fonts — to ensure your text is legible on all devices. Keep in mind that font weight can also impact how easy text is to read. If you use a custom font with a thin weight, aim for larger than the recommended sizes to increase legibility.
Test legibility in different contexts. For example, you need to test game text for legibility on each platform on which your game runs. If testing shows that some of your text is difficult to read, consider using a larger type size, increasing contrast by modifying the text or background colours, or using typefaces designed for optimised legibility, like the system fonts.
Testing a game on a new platform can show where text is hard to read.
Increasing text size and adding visible background shapes can help make text easier to read.
In general, avoid light font weights. For example, if you’re using system-provided fonts, prefer Regular, Medium, Semibold, or Bold font weights, and avoid Ultralight, Thin, and Light font weights, which can be difficult to see, especially when text is small.
Conveying hierarchy
Adjust font weight, size, and colour as needed to emphasise important information and help people visualise hierarchy. Be sure to maintain the relative hierarchy and visual distinction of text elements when people adjust text sizes.
Minimise the number of typefaces you use, even in a highly customised interface. Mixing too many different typefaces can obscure your information hierarchy and hinder readability, in addition to making an interface feel internally inconsistent or poorly designed.
Prioritise important content when responding to text-size changes. Not all content is equally important. When someone chooses a larger text size, they typically want to make the content they care about easier to read; they don’t always want to increase the size of every word on the screen. For example, when people increase text size to read the content in a tabbed window, they don’t expect the tab titles to increase in size. Similarly, in a game, people are often more interested in a character’s dialogue than in transient hit-damage values.
Using system fonts
Apple provides two typeface families that support an extensive range of weights, sizes, styles, and languages.
San Francisco (SF) is a sans serif typeface family that includes the SF Pro, SF Compact, SF Arabic, SF Armenian, SF Georgian, SF Hebrew, and SF Mono variants.
The phrase 'The quick brown fox jumps over the lazy dog.' shown in the San Francisco Pro font.
The system also offers SF Pro, SF Compact, SF Arabic, SF Armenian, SF Georgian, and SF Hebrew in rounded variants you can use to coordinate text with the appearance of soft or rounded UI elements, or to provide an alternative typographic voice.
New York (NY) is a serif typeface family designed to work well by itself and alongside the SF fonts.
The phrase 'The quick brown fox jumps over the lazy dog.' shown in the New York font.
You can download the San Francisco and New York fonts here.
The system provides the SF and NY fonts in the variable font format, which combines different font styles together in one file, and supports interpolation between styles to create intermediate ones.
Note
Variable fonts support optical sizing, which refers to the adjustment of different typographic designs to fit different sizes. On all platforms, the system fonts support dynamic optical sizes, which merge discrete optical sizes (like Text and Display) and weights into a single, continuous design, letting the system interpolate each glyph or letterform to produce a structure that’s precisely adapted to the point size. With dynamic optical sizes, you don’t need to use discrete optical sizes unless you’re working with a design tool that doesn’t support all the features of the variable font format.
To help you define visual hierarchies and create clear and legible designs in many different sizes and contexts, the system fonts are available in a variety of weights, ranging from Ultralight to Black, and — in the case of SF — several widths, including Condensed and Expanded. Because SF Symbols use equivalent weights, you can achieve precise weight matching between symbols and adjacent text, regardless of the size or style you choose.
The word 'text' shown in the SF Pro font, repeated in two rows of nine columns each. The rows show upright and italic styles, and the columns show font weights ranging from ultralight to black.
Note
SF Symbols provides a comprehensive library of symbols that integrate seamlessly with the San Francisco system font, automatically aligning with text in all weights and sizes. Consider using symbols when you need to convey a concept or depict an object, especially within text.
The system defines a set of typographic attributes — called text styles — that work with both typeface families. A text style specifies a combination of font weight, point size, and leading values for each text size. For example, the body text style uses values that support a comfortable reading experience over multiple lines of text, while the headline style assigns a font size and weight that help distinguish a heading from surrounding content. Taken together, the text styles form a typographic hierarchy you can use to express the different levels of importance in your content. Text styles also allow text to scale proportionately when people change the system’s text size or make accessibility adjustments, like turning on Larger Text in Accessibility settings.
Consider using the built-in text styles. The system-defined text styles give you a convenient and consistent way to convey your information hierarchy through font size and weight. Using text styles with the system fonts also ensures support for Dynamic Type and larger accessibility type sizes (where available), which let people choose the text size that works for them. For guidance, see Supporting Dynamic Type.
Modify the built-in text styles if necessary. System APIs define font adjustments — called symbolic traits — that let you modify some aspects of a text style. For example, the bold trait adds weight to text, letting you create another level of hierarchy. You can also use symbolic traits to adjust leading if you need to improve readability or conserve space. For example, when you display text in wide columns or long passages, more space between lines (loose leading) can make it easier for people to keep their place while moving from one line to the next. Conversely, if you need to display multiple lines of text in an area where height is constrained — for example, in a list row — decreasing the space between lines (tight leading) can help the text fit well. If you need to display three or more lines of text, avoid tight leading even in areas where height is limited. For developer guidance, see leading(_:).
Developer note
You can use the constants defined in Font.Design to access all system fonts — don’t embed system fonts in your app or game. For example, use Font.Design.default to get the system font on all platforms; use Font.Design.serif to get the New York font.
If necessary, adjust tracking in interface mockups. In a running app, the system font dynamically adjusts tracking at every point size. To produce an accurate interface mockup of an interface that uses the variable system fonts, you don’t have to choose a discrete optical size at certain point sizes, but you might need to adjust the tracking. For guidance, see Tracking values.
Using custom fonts
Make sure custom fonts are legible. People need to be able to read your custom font easily at various viewing distances and under a variety of conditions. While using a custom font, be guided by the recommended minimum font sizes for various styles and weights in Specifications.
Implement accessibility features for custom fonts. System fonts automatically support Dynamic Type (where available) and respond when people turn on accessibility features, such as Bold Text. If you use a custom font, make sure it implements the same behaviours. For developer guidance, see Applying custom fonts to text. In a Unity-based game, you can use Apple’s Unity plug-ins to support Dynamic Type. If the plug-in isn’t appropriate for your game, be sure to let players adjust text size in other ways.
Supporting Dynamic Type
Dynamic Type is a system-level feature that lets people adjust the size of visible text on their device to ensure readability and comfort. For related guidance, see Accessibility.
For a list of available Dynamic Type sizes, see Specifications. You can also download Dynamic Type size tables in the Apple Design Resources for each platform.
For developer guidance, see Text input and output. To support Dynamic Type in Unity-based games, use Apple’s Unity plug-ins.
Make sure your app's layout adapts to all font sizes. Verify that your design scales, and that text and glyphs are legible at all font sizes. Turn on Larger Accessibility Text Sizes in Settings > Accessibility > Display & Text Size > Larger Text, and confirm that your app remains comfortably readable.
Increase the size of meaningful interface icons as font size increases. If you use interface icons to communicate important information, make sure they’re easy to view at larger font sizes too. When you use SF Symbols, you get icons that scale automatically with Dynamic Type size changes.
Keep text truncation to a minimum as font size increases. In general, aim to display as much useful text at the largest accessibility font size as you do at the largest standard font size. Avoid truncating text in scrollable regions unless people can open a separate view to read the rest of the content. You can prevent text truncation in a label by configuring it to use as many lines as needed to display a useful amount of text. For developer guidance, see numberOfLines.
Consider adjusting your layout at large font sizes. When font size increases in a horizontally constrained context, inline items (like glyphs and timestamps) and container boundaries can crowd text and cause truncation or overlapping. To improve readability, consider using a stacked layout where text appears above secondary items. Multicolumn text can also be less readable at large sizes due to horizontal space constraints. Reduce the number of columns when the font size increases to avoid truncation and enhance readability. For developer guidance, see isAccessibilityCategory.
Maintain a consistent information hierarchy regardless of the current font size. For example, keep primary elements toward the top of a view even when the font size is very large, so that people don’t lose track of these elements.
Platform considerations
macOS
SF Pro is the system font in macOS. NY is available for Mac apps built with Mac Catalyst. macOS doesn't support Dynamic Type.
When necessary, use dynamic system font variants to match the text in standard controls. Dynamic system font variants give your text the same look and feel of the text that appears in system-provided controls. Use the variants listed below to achieve a look that’s consistent with other apps on the platform.
Dynamic font variant
API
Control content
controlContentFont(ofSize:)
Label
labelFont(ofSize:)
Menu
menuFont(ofSize:)
Menu bar
menuBarFont(ofSize:)
Message
messageFont(ofSize:)
Palette
paletteFont(ofSize:)
Title
titleBarFont(ofSize:)
Tool tips
toolTipsFont(ofSize:)
Document text (user)
userFont(ofSize:)
Monospaced document text (user fixed pitch)
userFixedPitchFont(ofSize:)
Bold system font
boldSystemFont(ofSize:)
System font
systemFont(ofSize:)
In general, prefer 2D text. The more visual depth text characters have, the more difficult they can be to read. Although a small amount of 3D text can provide a fun visual element that draws people’s attention, if you’re going to display content that people need to read and understand, prefer using text that has little or no visual depth.
A checkmark in a circle to indicate correct usage.
An X in a circle to indicate incorrect usage.
Make sure text looks good and remains legible when people scale it. Use a text style that makes the text look good at full scale, then test it for legibility at different scales.
Maximise the contrast between text and the background of its container. By default, the system displays text in white, because this colour tends to provide a strong contrast with the default system background material, making text easier to read. If you want to use a different text colour, be sure to test it in a variety of contexts.
If you need to display text that’s not on a background, consider making it bold to improve legibility. In this situation, you generally want to avoid adding shadows to increase text contrast. The current space might not include a visual surface on which to cast an accurate shadow, and you can’t predict the size and density of shadow that would work well with a person’s current Environment.
Keep text facing people as much as possible. If you display text that’s associated with a point in space, such as a label for a 3D object, you generally want to use billboarding — that is, you want the text to face the wearer regardless of how they or the object move. If you don’t rotate text to remain facing the wearer, the text can become impossible to read because people may view it from the side or a highly oblique angle. For example, imagine a virtual lamp that appears to be on a physical desk with a label anchored directly above it. For the text to remain readable, the label needs to rotate around the y-axis as people move around the desk; in other words, the baseline of the text needs to remain perpendicular to the person’s line of sight.

Writing


The words you choose within your app are an essential part of its user experience.
A sketch of a document and pencil, suggesting written content. The image is overlaid with rectangular and circular grid lines and is tinted yellow to subtly reflect the yellow in the original six-colour Apple logo.
Whether you’re building an onboarding experience, writing an alert, or describing an image for accessibility, designing through the lens of language will help people get the most from your app or game.
Getting started
Determine your app’s voice. Think about who you’re talking to, so you can figure out the type of vocabulary you’ll use. What types of words are familiar to people using your app? How do you want people to feel? The words for a banking app might convey trust and stability, for example, while the words in a game might convey excitement and fun. Create a list of common terms, and reference that list to keep your language consistent. Consistent language, along with a voice that reflects your app’s values, helps everything feel more cohesive.
Match your tone to the context. Once you’ve established your app’s voice, vary your tone based on the situation. Consider what people are doing while they’re using your app — both in the physical world and within the app itself. Are they exercising and reached a goal? Or are they trying to make a payment and received an error? Situational factors affect both what you say and how you display the text on the screen.
Compare the tone of these two examples. In the first, the tone is straightforward and direct, reflecting the seriousness of the situation. In the second, the tone is light and congratulatory.
Be clear. Choose words that are easily understood and convey the right thing. Check each word to be sure it needs to be there. If you can use fewer words, do so. When in doubt, read your writing out loud.
Write for everyone. For your app to be useful for as many people as possible, it needs to speak to as many people as possible. Choose simple, plain language and write with accessibility and localisation in mind, avoiding jargon and gendered terminology. For guidance, see Writing inclusively and VoiceOver; for developer guidance, see Localisation.
Best practices
Consider each screen’s purpose. Pay attention to the order of elements on a screen, and put the most important information first. Format your text to make it easy to read. If you’re trying to convey more than one idea, consider breaking up the text onto multiple screens, and think about the flow of information across those screens.
Be action oriented. Active voice and clear labels help people navigate through your app from one step to the next, or from one screen to another. When labelling buttons and links, it’s almost always best to use a verb. Prioritise clarity and avoid the temptation to be too cute or clever with your labels. For example, just saying “Send” often works better than “Let’s do it!” For links, avoid using “Click here” in favor of more descriptive words or phrases, such as “Learn more about UX Writing.” This is especially important for people using screen readers to access your app.
Build language patterns. Consistency builds familiarity, helping your app feel cohesive, intuitive, and thoughtfully designed. It also makes writing for your app easier, as you can return to these patterns again and again.
Adopt capitalization rules that align with your app’s style, then apply them consistently. While certain components, like button labels, have specific guidelines, how you format text reflects your app’s voice. Title case is generally considered formal, while sentence case is more casual. Choose a style for each UI element type and use it consistently throughout your app — for example, title case for all alerts or sentence case for all headlines.
Give clear guidance and use consistent language throughout processes with multiple steps. If your app has a flow that spans multiple screens, decide how you want to label the actions that take people from one step to the next. Begin with language like “Get Started” to indicate you’re starting a flow. You can use the button label to hint at the next step, or use terms like “Continue” or “Next,” but be consistent with what you choose. Make it clear when a flow is complete by using language like “Done.”
Use possessive pronouns sparingly. Possessive pronouns like my and your are often unnecessary to establish context. For example, “Favourites” conveys the same message as “Your Favourites,” and is more succinct. If you do use possessive pronouns, use them consistently throughout your app, and try not to switch perspectives. Avoid using we altogether because it may be unclear who the “we” in question refers to. This is particularly problematic in error messages like “We’re having trouble loading this content.” Something like “Unable to load content” is much clearer.
Write for how people use each device. People may use your app on several types of devices. While your language needs to be consistent across them, think about where it would be helpful to adjust your text to make it suitable for different devices. Make sure you describe gestures correctly on each device — for example, not saying "click" for a touch device where you mean "tap."
Where and how people use a device, its screen size, and its location all affect how you write for your app. Small screens require brevity. Bigger screens also require brevity, as the text must be large for people to see it from a distance.
Provide clear next steps on any blank screens. An empty state, like a completed to-do list or bookmarks folder with nothing in it, can provide a good opportunity to make people feel welcome and educate them about your app. Empty states can also showcase your app’s voice, but make sure that the content is useful and fits the context. An empty screen can be daunting if it isn’t obvious what to do next, so guide people on actions they can take, and give them a button or link to do so if possible. Remember that empty states are usually temporary, so don’t show crucial information that could then disappear.
Write clear error messages. It’s always best to help people avoid errors. When an error message is necessary, display it as close to the problem as possible, avoid blame, and be clear about what someone can do to fix it. For example, “That password is too short” isn’t as helpful as “Choose a password with at least 8 characters.” Remember that errors can be frustrating. Interjections like “oops!” or “uh-oh” are typically unnecessary and can sound insincere. If you find that language alone can’t address an error that’s likely to affect many people, use that as an opportunity to rethink the interaction.
Choose the right delivery method. There are many ways to get people’s attention, whether or not they are actively using your app. When there’s something you want to communicate, consider the urgency and importance of the message. Think about the context in which someone might see the message, whether it requires immediate action, and how much supporting information someone might need. Choose the correct delivery method, and use a tone appropriate for the situation. For guidance, see Notifications, Alerts, and Action sheets.
Keep settings labels clear and simple. Help people easily find the settings they need by labelling them as practically as possible. If the setting label isn't enough, add an explanation. Describe what it does when turned on, and people can infer the opposite.
If you need to direct someone to a setting, provide a direct link or button, rather than trying to describe its location. For guidance, see Settings.
Show hints in text fields. If your app allows people to enter their own text, like account or contact information, label all fields clearly, and use hint or placeholder text so people know how to format the information. You can give an example in hint text, like “name@example.com,” or describe the information, such as “Your name.” Show errors right next to the field, and instruct people how to enter the information correctly, rather than scolding them for not following the rules. “Use only letters for your name” is better than “Don’t use numbers or symbols.” Avoid robotic error messages with no helpful information, like “Invalid name.” For guidance, see Text fields.
