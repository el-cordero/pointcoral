# pointcoralstudio

pointcoralstudio is the companion of pointcoral for working with the
mouse. It uses the same project folder, so you can switch between the
two at any time.

**It is still in development**, so things may change between versions.
The code is on [GitHub](https://github.com/el-cordero/pointcoralstudio),
and problems can be reported
[there](https://github.com/el-cordero/pointcoralstudio/issues).

![Labeling points.](figures/app-points.jpg)

Labeling points.

``` r

# install.packages("pak")
pak::pak("el-cordero/pointcoral")
pak::pak("el-cordero/pointcoralstudio")

pointcoralstudio::open_studio()
```

It opens in your browser, but runs on your computer and works without
internet. In RStudio you can also choose **Open pointcoralstudio** from
the Addins menu.

## Start

Create a project, open one, or try it with two sample photos. The Start
tab shows what is done and what comes next.

![The Start tab lists the steps of a project.](figures/app-start.jpg)

The Start tab lists the steps of a project.

You never have to save. Every change goes to the project folder at once,
and a backup is made each time you open the project. To come back later,
run `Open_project.R` from the project folder, or pick the project from
the list.

## Import

- **Photos.** Choose a folder.
- **Points from another program.** Choose a file or a folder and press
  *Check files*. If it does not know the program, it shows the first
  rows and asks which column is which. It remembers your answer.
- **New points.** Places random or gridded points on photos that have
  none.
- **Site, transect, depth, and date.** Pick the parts of the photo name
  or folder that hold them, and check the preview.

## Labels

Read your code list, or type names in the table. To make a category,
tick the labels, type a name, and press *Group*. Labels stay separate
until you group them. You can keep several sets of groups, such as a
detailed one and a simple one, and choose between them when you write
results.

## Points

| To                    | Do this                                          |
|:----------------------|:-------------------------------------------------|
| Label a point         | Click it, then click a label or press its number |
| Find a label          | Press /, type part of the name, press Enter      |
| Go to the next point  | Press the right arrow key                        |
| Go to the next photo  | Press N                                          |
| Zoom                  | Scroll                                           |
| Move around the photo | Drag                                             |
| Select several points | Hold Shift and drag a box                        |
| Flag a point          | Press F                                          |
| Hide the points       | Press H                                          |
| Undo                  | Press Ctrl+Z, or Cmd+Z on a Mac                  |

**Move** drags one point. **Shift all** moves every point on the photo
together. You can type a reason, which is saved with the edit history.
Move points only when they do not sit where they were placed, for
example because the photo was cropped afterwards. If the label is wrong,
change the label.

Under **View** you can change brightness, contrast, and sharpness, or
correct the blue cast of the water. This changes only what you see.

### Outlines and lengths

Choose **Area** and click around a colony, then click the first corner
to finish. Click a label to say what it is, and type a name if you want
one.

![An outline with three corners selected.](figures/app-outline.jpg)

An outline with three corners selected.

Click an outline to change it.

| To | Do this |
|:---|:---|
| Move a corner | Drag it |
| Add a corner | Click or drag an edge |
| Remove a corner | Right-click it, or select it and press Delete |
| Move several corners | Hold Shift and click them or drag a box, then drag one of them |
| Select every corner | Press Ctrl+A, or Cmd+A on a Mac |
| Move by one pixel | Press the arrow keys |
| Remove the outline | Press Delete with no corner selected |

No scale is needed. Without one, an area is a share of the photo and a
length is in pixels, and the results say that no scale was set. To get
centimeters, choose **Scale**, click both ends of a length you know, and
type it. You can do this before or after drawing. Everything on the
photo is updated.

### Options

The app does not stop you with questions. Under **Options** you can have
it ask for a name after each outline, or for a reason after each move.

## Check

Lists what still needs attention, such as points without a label, photos
that were not found, or damaged files. *Look through one label* shows
what is under every point with the same label, so mistakes stand out.

![Small pictures of the points labeled sponge.](figures/app-check.jpg)

Small pictures of the points labeled sponge.

## Photos

Contact sheets, transect strips, and quadrats cut from a mosaic. See
[Photos and
transects](https://el-cordero.github.io/pointcoral/articles/photos-and-transects.md).

## Results

Writes the Excel workbook, a chart, and a report for the browser or
Word. Files are in `6_results`.

![The Results tab.](figures/app-results.jpg)

The Results tab.
