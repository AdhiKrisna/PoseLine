<img width="479" height="587" alt="Screenshot 2026-05-14 at 10 49 16" src="https://github.com/user-attachments/assets/ebc19448-5c43-4b2e-97d4-8bbf3a70611f" />
# PoseLine

<p align="center">
  <img src="assets/images/poseline-logo.png" width="140"/>
</p>

<p align="center">
  An app that helps character-focused illustrators instantly transform human pose references into proportional pose outlines ready for sketching and drawing.
</p>

---

## Overview

PoseLine is an offline iPad app built with SwiftUI that streamlines the workflow of creating proportional human pose references for illustrators and digital artists.

Instead of manually constructing anatomy guidelines from reference images, users can capture or import a pose and instantly generate a simplified proportional outline that is ready to draw over.

The app focuses on reducing repetitive setup work so artists can spend more time refining style, motion, and expression.

---

## Problem Statement

Character-focused illustrators often spend a significant amount of time manually constructing proportional pose guidelines before they can begin sketching.

PoseLine accelerates this workflow by:
- Detecting human body poses from images
- Converting them into simplified proportional outlines
- Providing a built-in drawing workspace
- Organizing pose references into reusable collections

---

## Features

### Vision-Based Pose Transformation
- Detects human body joints using Apple Vision framework
- Generates simplified proportional pose outlines
- Supports camera capture and gallery import
- Helps artists quickly establish anatomy proportions

### Integrated Drawing Canvas
- Built-in sketching workspace using PencilKit
- Draw directly over generated poses
- Reduces context switching between apps

### Pose Library Management
- Save generated poses locally
- Organize poses into custom categories
- Reuse references efficiently during illustration workflows

### Export Workflow
- Export sketches and pose references
- Continue refinement in illustration apps like Procreate

---

## Tech Stack

- SwiftUI
- SwiftData
- Vision
- PencilKit
- UIKit
- PhotosUI
- Combine

---

## Screenshots

<p align="center">
  <img src="assets/exp1.png" width="260"/>
  <img src="assets/showcase.png" width="260"/>
  <img src="assets/home.png" width="260"/>
  <img src="assets/exp2.png" width="260"/>
</p>

---

## Developer

Made Vidyatma Adhi Krisna

---

## Notes

This project was developed as part of an exploration into computer vision-assisted creative workflows for digital illustration.
