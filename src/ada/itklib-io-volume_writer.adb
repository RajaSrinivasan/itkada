with Itklib.Supported;
with Itklib.Thin;
with Itklib.Thin.Formats;

package body Itklib.IO.Volume_Writer with SPARK_Mode => Off is

   function Create return Filter is
   begin
      return Result : Filter do
         Result.Set_Raw_Handle
           (Itklib.Thin.Formats.Factory_Writer_New (Img.Pixel_Kind_Id, Img.Image_Dimension));
      end return;
   end Create;

   procedure Set_File_Name (F : in out Filter; Path : String) is
   begin
      Thin.Writer_Set_File (F.Raw_Handle, Path);
   end Set_File_Name;

   procedure Set_Input (F : in out Filter; Image : Img.Image) is
   begin
      Thin.Set_Input (F.Raw_Handle, Image.Raw_Handle);
   end Set_Input;

begin
   if not Itklib.Supported.Image_Built (Img.Pixel_Kind_Id, Img.Image_Dimension) then
      raise Unsupported_Instantiation
        with "volume writer is not built for this pixel kind and dimension";
   end if;
end Itklib.IO.Volume_Writer;
