# Overview
This is a basic active ragdoll in Godot 4.8. 

## Resources
- "Improving ragdolls forever" by *Lincoln Margison - Game Development* on YouTube
  - https://youtu.be/yY6vck8SuCY?si=QVN1_F_rzoFx8X-P
- "Active Ragdoll / Physics Animations in Godot 4.0" by *Crigz Vs Game Dev* on YouTube
  - https://youtu.be/0MHY2TDeMLM?si=y_Fdau7JQgh77WYQ
- Character model from Mixamo
  - https://www.mixamo.com/#/?page=1&type=Character 

# Project Structure
```
\---ragdoll-proj
    |   project.godot
    |   x_bot_anim.tscn
    |   x_bot_ragdoll.tscn
    |
    +---imports
    |       Idle.fbx
    |       Idle.fbx.import
    |       jog.res
    |       Jogging.fbx
    |       Jogging.fbx.import
    |       Take 001.res
    |       X Bot.fbx
    |       X Bot.fbx.import
    |
    +---main scenes
    |       funscene.tscn
    |       main.tscn
    |
    \---scripts
            grab_objects.gd
            grab_objects.gd.uid
            physics_animation.gd
            physics_animation.gd.uid
            tools.gd
            tools.gd.uid
```
