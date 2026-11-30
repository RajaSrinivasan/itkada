with Itklib.Supported;
with Itklib.Thin;
with Itklib.Thin.Formats;

package body Itklib.Filters.Image_Grid.Slice with SPARK_Mode => Off is

   function Create return Filter is
   begin
      return Result : Filter do
         Result.Set_Raw_Handle (Itklib.Thin.Formats.Slice_New (Volume.Pixel_Kind_Id));
      end return;
   end Create;

   procedure Set_Input (F : in out Filter; Image : Volume.Image) is
   begin
      Thin.Set_Input (F.Raw_Handle, Image.Raw_Handle);
   end Set_Input;

   procedure Set_Slice
     (F : in out Filter; Axis : Positive; Index : Interfaces.Integer_64) is
   begin
      Itklib.Thin.Formats.Slice_Set (F.Raw_Handle, Axis, Index);
   end Set_Slice;

   function Get_Output (F : Filter) return Plane.Image is
   begin
      return Plane.From_Handle (Thin.Get_Output (F.Raw_Handle));
   end Get_Output;

begin
   if Volume.Image_Dimension /= 3 or else Plane.Image_Dimension /= 2
     or else Volume.Pixel_Kind_Id /= Plane.Pixel_Kind_Id
     or else not Itklib.Supported.Image_Built (Volume.Pixel_Kind_Id, 3)
   then
      raise Unsupported_Instantiation
        with "Slice extracts a 2D plane from a built 3D image";
   end if;
end Itklib.Filters.Image_Grid.Slice;
