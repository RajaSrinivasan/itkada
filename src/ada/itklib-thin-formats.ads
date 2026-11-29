with Interfaces;
with Itklib.Thin;
with System;

package Itklib.Thin.Formats with SPARK_Mode => Off is
   --  Medical formats and slice extraction. PNG stays on Itklib.Thin.

   function Factory_Reader_New
     (Kind : Itklib.Pixel_Kind; Dimension : Positive) return System.Address;
   function Factory_Writer_New
     (Kind : Itklib.Pixel_Kind; Dimension : Positive) return System.Address;
   function Dicom_Series_New (Kind : Itklib.Pixel_Kind) return System.Address;
   procedure Dicom_Series_Set_Directory (Handle : System.Address; Path : String);
   function Slice_New (Kind : Itklib.Pixel_Kind) return System.Address;
   procedure Slice_Set (Handle : System.Address; Axis : Positive; Index : Interfaces.Integer_64);

   type Probe is record
      Dimension : Natural := 0;
      Components : Natural := 0;
      Pixel : Itklib.Pixel_Kind := Itklib.UInt16;
      Known_Pixel : Boolean := False;
      Size : Itklib.Thin.Extent_Array (1 .. 4) := [others => 0];
      Spacing : Itklib.Thin.Double_Array (1 .. 4) := [others => 0.0];
      Origin : Itklib.Thin.Double_Array (1 .. 4) := [others => 0.0];
      Direction : Itklib.Thin.Double_Array (1 .. 16) := [others => 0.0];
      Slices : Natural := 0;
   end record;

   function Probe_Image (Path : String) return Probe;
   function Probe_Dicom_Series (Path : String) return Probe;
end Itklib.Thin.Formats;
