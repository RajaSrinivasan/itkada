with Interfaces;
with Itklib.Images;
with Itklib.Process_Object;

generic
   with package Volume is new Itklib.Images (<>);
   with package Plane is new Itklib.Images (<>);
package Itklib.Filters.Image_Grid.Slice with SPARK_Mode => Off is
   --  One plane from a 3D image. Axis is 1, 2, or 3 (x, y, or z). Index
   --  selects the plane along that axis. The other two axes stay.

   type Filter is limited new Itklib.Process_Object.Object with private;

   function Create return Filter;
   procedure Set_Input (F : in out Filter; Image : Volume.Image);
   procedure Set_Slice
     (F : in out Filter; Axis : Positive; Index : Interfaces.Integer_64);
   function Get_Output (F : Filter) return Plane.Image;

private
   type Filter is limited new Itklib.Process_Object.Object with null record;
end Itklib.Filters.Image_Grid.Slice;
